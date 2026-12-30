module watchdog #(
	parameter clk_hz= 50_000_000,
	parameter timeout_ms = 100)
	(input wire clk, input wire rst, input wire valid, output reg target_lost);
	
	localparam timeout = (clk_hz/1000) * (timeout_ms);

	reg [$clog2(timeout)-1:0] counter= 16'b0;
	
	always @(posedge clk)
		begin
			if (rst)
				counter<=0;
			else if(valid)
				counter<=0;
			else if (counter != timeout-1)
				counter<=counter+1'b1;
		end
	
	
	always @(posedge clk)
		begin
			if (rst)
				target_lost<=0;
			else if (valid)
				target_lost<=1'b0;
			else if (counter == timeout-1)
				target_lost<=1'b1;
		end
	
	
endmodule
