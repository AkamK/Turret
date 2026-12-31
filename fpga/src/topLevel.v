// Top level: UART RX -> decoder -> watchdog + PID (per axis) -> stepper drivers
//   uart_rx  : from the USB-UART adapter's TX pin (3.3 V!)
//   GPIO[3:0]: pan motor  (X) IN1..IN4
//   GPIO[7:4]: tilt motor (Y) IN1..IN4
//   rst_n    : KEY0 (DE10-Lite buttons are active-low)
//
// Gain scale (all terms output a driver increment; ~86 increment = 1 step/s):
//   P = KP * error                      (KP = 200 -> 1 px = 200)
//   I = (KI * sum of error) >>> KI_SHIFT (sum grows once per message)
//   D = (KD * change in error) >>> KD_SHIFT
// KD = 0 turns D off. I can't be fully off (KI = 0 divides by zero in
// i_controller), so start it tiny with a large KI_SHIFT and raise from there.

module topLevel #(
    parameter CLK_HZ        = 50_000_000,
    parameter BAUD_RATE     = 115200,
    parameter KP            = 450,
    parameter KI            = 1,
    parameter KI_SHIFT      = 4,     // KI = 1/16 to start: very gentle
    parameter KD            = 150,//200
    parameter KD_SHIFT      = 0,     // KD = 0: D off until P is tuned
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

    // =====================================================================
    // Pan (X) axis: P + I + D -> summer -> driver
    // =====================================================================
    wire signed [21:0] xP, xI, xD, xInc;

    p_controller #(
        .clk_hz  (CLK_HZ),
        .kp      (KP),
        .deadzone(DEADZONE)
    ) p_pan (
        .clk        (clk),
        .direction  (xErr),
        .target_lost(target_lost),
        .rst        (rst),
        .increment  (xP)
    );

    i_controller #(
        .clk_hz       (CLK_HZ),
        .ki           (KI),
        .shift        (KI_SHIFT),
        .max_step_rate(MAX_STEP_RATE),
        .deadzone     (DEADZONE)
    ) i_pan (
        .clk        (clk),
        .direction  (xErr),
        .target_lost(target_lost),
        .valid      (valid),
        .rst        (rst),
        .increment  (xI)
    );

    d_controller #(
        .clk_hz       (CLK_HZ),
        .kd           (KD),
        .shift        (KD_SHIFT),
        .max_step_rate(MAX_STEP_RATE),
        .deadzone     (DEADZONE)
    ) d_pan (
        .clk        (clk),
        .direction  (xErr),
        .target_lost(target_lost),
        .valid      (valid),
        .rst        (rst),
        .increment  (xD)
    );

    summer #(
        .clk_hz       (CLK_HZ),
        .max_step_rate(MAX_STEP_RATE)
    ) sum_pan (
        .pInput   (xP),
        .iInput   (xI),
        .dInput   (xD),
        .increment(xInc)
    );

    driver #(
        .clk_hz       (CLK_HZ),
        .max_step_rate(MAX_STEP_RATE),
        .direction    (1)              // flip if pan turns the wrong way
    ) pan (
        .clk      (clk),
        .rst      (rst),
        .increment(xInc),
        .GPIO     (GPIO[3:0])
    );

    // =====================================================================
    // Tilt (Y) axis: P + I + D -> summer -> driver
    // =====================================================================
    wire signed [21:0] yP, yI, yD, yInc;

    p_controller #(
        .clk_hz  (CLK_HZ),
        .kp      (KP),
        .deadzone(DEADZONE)
    ) p_tilt (
        .clk        (clk),
        .direction  (yErr),
        .target_lost(target_lost),
        .rst        (rst),
        .increment  (yP)
    );

    i_controller #(
        .clk_hz       (CLK_HZ),
        .ki           (KI),
        .shift        (KI_SHIFT),
        .max_step_rate(MAX_STEP_RATE),
        .deadzone     (DEADZONE)
    ) i_tilt (
        .clk        (clk),
        .direction  (yErr),
        .target_lost(target_lost),
        .valid      (valid),
        .rst        (rst),
        .increment  (yI)
    );

    d_controller #(
        .clk_hz       (CLK_HZ),
        .kd           (KD),
        .shift        (KD_SHIFT),
        .max_step_rate(MAX_STEP_RATE),
        .deadzone     (DEADZONE)
    ) d_tilt (
        .clk        (clk),
        .direction  (yErr),
        .target_lost(target_lost),
        .valid      (valid),
        .rst        (rst),
        .increment  (yD)
    );

    summer #(
        .clk_hz       (CLK_HZ),
        .max_step_rate(MAX_STEP_RATE)
    ) sum_tilt (
        .pInput   (yP),
        .iInput   (yI),
        .dInput   (yD),
        .increment(yInc)
    );

    driver #(
        .clk_hz       (CLK_HZ),
        .max_step_rate(MAX_STEP_RATE),
        .direction    (0)              // flip if tilt moves the wrong way
    ) tilt (
        .clk      (clk),
        .rst      (rst),
        .increment(yInc),
        .GPIO     (GPIO[7:4])
    );

endmodule