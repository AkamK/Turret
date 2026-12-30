// Top level: UART RX -> decoder -> watchdog + P controllers -> stepper drivers
//   uart_rx  : from the USB-UART adapter's TX pin (3.3 V!)
//   GPIO[3:0]: pan motor  (X) IN1..IN4
//   GPIO[7:4]: tilt motor (Y) IN1..IN4
//   rst_n    : KEY0 (DE10-Lite buttons are active-low)

module topLevel #(
    parameter CLK_HZ        = 50_000_000,
    parameter BAUD_RATE     = 115200,
    parameter KP            = 200,   // full speed at ~200 px off
    parameter DEADZONE      = 5,     // pixels
    parameter MAX_STEP_RATE = 700,   // steps/s
    parameter TIMEOUT_MS    = 300    // no message for this long = target lost
)(
    input  wire       clk,       // MAX10_CLK1_50
    input  wire       rst_n,     // KEY0, low when pressed
    input  wire       uart_rx,
    output wire [7:0] GPIO
);

    // ---------------- Reset synchroniser ----------------
    reg [1:0] rst_sync = 2'b11;
    always @(posedge clk) rst_sync <= {rst_sync[0], ~rst_n};
    wire rst = rst_sync[1];

    // ---------------- UART receiver ----------------
    wire       rxIRQ;
    wire       rxIRQClear;
    wire [7:0] rxByte;

    reciever #(
        .clkFreq  (CLK_HZ),
        .baudRate (BAUD_RATE),
        .dataWidth(8)
    ) uart (
        .clk       (clk),
        .rst       (rst),
        .dIn       (uart_rx),
        .rxIRQClear(rxIRQClear),
        .rxIRQ     (rxIRQ),
        .dOut      (rxByte),
        .rxIRQ_Clear()                 // unused
    );

    // ---------------- Decoder: "x,y\n" -> signed X, Y + valid pulse ----------------
    wire signed [10:0] xErr, yErr;
    wire               valid;

    decoder dec (
        .bits       (rxByte),
        .clk        (clk),
        .rst        (rst),
        .rxIRQ      (rxIRQ),
        .rxIRQClear (rxIRQClear),
        .x_Direction(xErr),
        .y_Direction(yErr),
        .valid      (valid)
    );

    // ---------------- Watchdog: target_lost while no messages ----------------
    wire target_lost;

    watchdog #(
        .clk_hz    (CLK_HZ),
        .timeout_ms(TIMEOUT_MS)
    ) wd (
        .clk        (clk),
        .rst        (rst),
        .valid      (valid),
        .target_lost(target_lost)
    );

    // ---------------- P controllers ----------------
    wire signed [21:0] xInc, yInc;

    p_controller #(
        .clk_hz  (CLK_HZ),
        .kp      (KP),
        .deadzone(DEADZONE)
    ) p_pan (
        .clk        (clk),
        .direction  (xErr),
        .target_lost(target_lost),
        .rst        (rst),
        .increment  (xInc)
    );

    p_controller #(
        .clk_hz  (CLK_HZ),
        .kp      (KP),
        .deadzone(DEADZONE)
    ) p_tilt (
        .clk        (clk),
        .direction  (yErr),
        .target_lost(target_lost),
        .rst        (rst),
        .increment  (yInc)
    );

    // ---------------- Stepper drivers ----------------
    driver #(
        .clk_hz       (CLK_HZ),
        .max_step_rate(MAX_STEP_RATE),
        .direction    (1)              // flip to 0 if pan turns the wrong way
    ) pan (
        .clk      (clk),
        .rst      (rst),
        .increment(xInc),
        .GPIO     (GPIO[3:0])
    );
	 
	 //y motor

    driver #(
        .clk_hz       (CLK_HZ),
        .max_step_rate(MAX_STEP_RATE),
        .direction    (0)              // flip to 0 if tilt moves the wrong way
    ) tilt (
        .clk      (clk),
        .rst      (rst),
        .increment(yInc),
        .GPIO     (GPIO[7:4])
    );

endmodule