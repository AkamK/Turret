


module serialiser #(parameter lengthOfReg=8)(input clk, input shiftEn, input reset,input load, input [lengthOfReg-1:0] dIn, output  dOut);
	
	reg [lengthOfReg-1:0] shiftReg;
	
	assign dOut=shiftReg[0];
	always @ (posedge clk)
		begin
			
			if (reset)
				shiftReg<={lengthOfReg{1'b1}};
			else
			begin
				
				if(load)
					shiftReg<=dIn;
				else if(shiftEn) begin
						shiftReg<={1'b1, shiftReg[lengthOfReg-1:1]};
				end
				
			end
		end
	
endmodule