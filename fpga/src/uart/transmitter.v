
module transmitter #(parameter clkFreq=50000000, parameter baudRate=115200, parameter dataWidth=8)(input clk, input rst, input [dataWidth-1:0] dIn, input txStart, output txReady, output dOut);
	
	
	wire [dataWidth+1:0] transmitterPacket;
	
	wire baudClk;
	
	assign transmitterPacket={1'b1, dIn, 1'b0};
	
	serialiser #(dataWidth+2) cereal (clk, baudClk, rst,txStart, transmitterPacket, dOut);
	
	baudClkGenl #(0, clkFreq,baudRate,dataWidth+2) clkGen (clk, txStart, rst, txReady, baudClk);
	
	
	
	
endmodule