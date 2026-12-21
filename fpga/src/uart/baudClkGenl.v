

module baudClkGenl #(parameter reciever =0, parameter clkFreq=50000000, parameter baudRate=115200, parameter numberOfClks= 8)
(input clk, input start,input rst, output reg ready, output reg baudClk);
	
	
	localparam counterMax = clkFreq / baudRate;
	localparam maxBits=  $clog2(counterMax);
	
	reg [ maxBits-1: 0] counter;
	reg [ $clog2(numberOfClks): 0] clkCounter;
	
	always @ (posedge clk)
		begin : counterForBaudClk
			if (rst)
				counter<={maxBits{1'b0}};
			else
			begin
				
				baudClk<=1'b0;
				
				if (clkCounter>0)
				
					if (counter<counterMax -1 ) begin
						counter<=counter+1'b1;
					end
					else begin
						//its at max counter
						baudClk<=1'b1;
						counter<=0;
					end
				else begin
					
					if (reciever)
						counter<=counterMax/2;
					else
						counter<=0;
				end
			end
		
		end
		
	always @ (posedge clk)
		begin : counterForBaudClocks
			if (rst)
				clkCounter<={$clog2(numberOfClks){1'b0}};
			else
			begin
				if (start)
					clkCounter<=numberOfClks;
				else if (baudClk)
					clkCounter<=clkCounter-1'b1;
			end
		end
		
		
	
	always @ (posedge clk)
		begin : readyBit
			if (rst)
				ready<=1'b1;
			else
			begin
				if (start)
					ready<=1'b0;
				else if (! clkCounter)
					ready<=1'b1;
			end
		end
		
	
endmodule