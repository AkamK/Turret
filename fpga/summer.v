

module summer
	#(parameter clk_hz= 50_000_000,
	parameter max_step_rate= 700)
	(input wire signed [21:0] pInput, input wire signed [21:0] iInput, input wire signed [21:0] dInput, output wire signed [21:0] increment);
	
	localparam  integer maxMagnitude = ((64'd1 << 32)/clk_hz)*max_step_rate;
	
	//2^20 is over a million so this is big enough
	
	wire signed [21:0] sum, pMag, iMag, dMag;
	
	assign pMag= (pInput>maxMagnitude) ? maxMagnitude : (pInput<-maxMagnitude) ? -maxMagnitude : pInput;
	//i mag might me unesccary but, just for mirroring
	assign iMag= (iInput>maxMagnitude) ? maxMagnitude : (iInput<-maxMagnitude) ? -maxMagnitude : iInput;
	assign dMag= (dInput>maxMagnitude) ? maxMagnitude : (dInput<-maxMagnitude) ? -maxMagnitude : dInput;
	
	assign sum = pMag+ iMag + dMag;
	
	assign increment = (sum> maxMagnitude) ? maxMagnitude : (sum<-maxMagnitude) ? -maxMagnitude : sum;
	
	
	
endmodule
