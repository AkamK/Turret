

module reciever #(parameter clkFreq=50000000, parameter baudRate=115200, parameter dataWidth=8)
(input clk, input rst, input dIn, input rxIRQClear, output reg rxIRQ, output [dataWidth-1:0] dOut, output rxIRQ_Clear);
	
	
	wire detectedEdge;
	wire synchronousData;
	wire ready;
	wire baudClk;
	reg start;
	
	synchroniser sync (clk, rst, dIn, synchronousData);
	
	edgeDetector detector( clk,  rst,synchronousData, detectedEdge);
	
	shitRegister #(dataWidth) shiftReg (clk, baudClk, rst, synchronousData, dOut);
	
	baudClkGenl #(1, clkFreq, baudRate, dataWidth+1) clkGen (clk, start, rst, ready, baudClk);
	
	localparam IDLE=3'b001, RECIEVING=3'b010, INT=3'b100;
	
	reg [2:0] state, nextState;
	always @(posedge clk)
		begin
			if (rst)
				state<=IDLE;
				
			else
				state<=nextState;
		end
		
	always @(*)
		begin
			nextState= state;//hold value
			start=1'b0;
			
			case (state)
				IDLE:
					begin
						
						if (detectedEdge) begin
							nextState=RECIEVING;
							start=1'b1;
						end
					end
				RECIEVING:
				begin//start is back to zero, go to intertup when ready is asserted
				
					if (ready && ! start)
						nextState=INT;
					
				end
				INT:
				begin
					nextState=IDLE;
				end
			endcase
		end
		
		
		
		always @(posedge clk)
		begin : interrupt
			if(state==INT)
				rxIRQ<=1'b1;
			else
				begin
					//only make interrupt when clear is asserted
					if(rxIRQClear)
						rxIRQ<=1'b0;
				end
		end
	
	
	
endmodule
