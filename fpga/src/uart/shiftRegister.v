

module shitRegister #(parameter lengthOfReg=8)(input clk, input shiftEn, input reset, input dIn, output [lengthOfReg-1:0] dOut);

	
	
	reg [lengthOfReg-1:0] shiftReg; //need to sample first bit
	
	always @(posedge clk)
		begin
			if (reset)
				shiftReg<={(lengthOfReg){1'b1}};
			else begin
				if (shiftEn)
				begin
					shiftReg[lengthOfReg-1]<=dIn;
					shiftReg[lengthOfReg-2:0]<=shiftReg[lengthOfReg-1:1];
				end
			end
		end
		
	assign dOut = shiftReg;
endmodule
