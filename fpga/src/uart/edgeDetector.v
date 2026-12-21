

module edgeDetector (input clk, input rst, input dIn, output detect);

	wire [1:0] dOut;
	shitRegister #(2) sr(clk, 1'b1, rst, dIn, dOut);
	
	assign detect = dOut==2'b01;
endmodule
