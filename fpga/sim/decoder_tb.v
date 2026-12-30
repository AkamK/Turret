`timescale 1ns/1ps

module decoder_tb;

    // ---------------- Signals ----------------
    reg               clk   = 0;
    reg               rst   = 1;
    reg               rxIRQ = 0;
    reg         [7:0] bits  = 0;

    wire              rxIRQClear;
    wire signed [10:0] xDirection;
    wire signed [10:0] yDirection;
    wire              valid;

    decoder dut (.bits(bits), .clk(clk), .rst(rst), .rxIRQ(rxIRQ), .rxIRQClear(rxIRQClear),
                 .x_Direction(xDirection), .y_Direction(yDirection), .valid(valid));

    always #10 clk = ~clk;   // 50 MHz

    integer errors = 0;

    // ---------------- Capture every valid pulse ----------------
    // Records the outputs on the cycle valid is high, and counts pulses.
    reg signed [10:0] got_x, got_y;
    integer           valid_count = 0;

    always @(posedge clk) begin
        if (valid) begin
            got_x       <= xDirection;
            got_y       <= yDirection;
            valid_count <= valid_count + 1;
        end
    end

    // ---------------- Tasks ----------------

    // Models the UART receiver: put a byte on 'bits', raise rxIRQ,
    // hold it until the decoder clears it, then idle a few cycles.
    task send_byte(input [7:0] c);
        begin
            @(negedge clk);
            bits  <= c;
            rxIRQ <= 1'b1;
            @(posedge clk);
            while (!rxIRQClear) @(posedge clk);   // wait for the clear
            rxIRQ <= 1'b0;
            repeat (3) @(posedge clk);            // gap between bytes
        end
    endtask

    // Sends every character of a string. Verilog strings are right-aligned in
    // the vector, so unused leading bytes are 0 and get skipped.
    task send_message(input [8*16-1:0] msg);
        integer i;
        begin
            for (i = 15; i >= 0; i = i - 1)
                if (msg[i*8 +: 8] != 8'd0)
                    send_byte(msg[i*8 +: 8]);
        end
    endtask

    // Checks that exactly one new valid pulse happened with the expected pair.
    task check_pair(input integer exp_x, input integer exp_y, input integer exp_count);
        begin
            @(negedge clk);   // let any final updates land
            if (valid_count !== exp_count) begin
                $display("FAIL: expected %0d valid pulses so far, got %0d", exp_count, valid_count);
                errors = errors + 1;
            end
            else if (got_x !== exp_x || got_y !== exp_y) begin
                $display("FAIL: expected (%0d, %0d), got (%0d, %0d)", exp_x, exp_y, got_x, got_y);
                errors = errors + 1;
            end
            else
                $display("PASS: (%0d, %0d)", got_x, got_y);
        end
    endtask

    // ---------------- Test sequence ----------------
    initial begin
        repeat (3) @(posedge clk);
        rst <= 1'b0;

        send_byte("\n");                 // sync: decoder starts in WAIT_FOR_NEW_LINE

        send_message("-1,1\n");
        check_pair(-1, 1, 1);

        send_message("20,900\n");
        check_pair(20, 900, 2);

        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("%0d TEST(S) FAILED", errors);
        $stop;
    end

endmodule
