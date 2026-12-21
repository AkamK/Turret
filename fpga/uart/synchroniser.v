module synchroniser (input clk, input rst, input async, output sync);
	
	
	
	reg [1:0] shiftReg;
	
	assign sync=shiftReg[1];
	
	always @ (posedge clk)
	begin
			if (rst)
				shiftReg<=2'b00;
			else
				shiftReg<={shiftReg[0], async};
	end
	
endmodule