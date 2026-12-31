

module i_controller #(
	parameter clk_hz= 50_000_000,
	parameter ki=1,
	parameter shift =4,//ki defaults too .0625
	parameter max_step_rate=700,
	
	parameter deadzone=5 //5 pixels
	)
	(input wire clk,
	input signed [10:0] direction,//direction to move in
	input wire target_lost, input wire valid,
	input wire rst,
	output wire signed [21:0] increment);
	
	
	localparam integer maxIncrement = ((64'd1 << 32)/clk_hz)*max_step_rate;
	localparam integer maxSum       = (maxIncrement * 2**shift)/ki;

	reg signed [$clog2(maxSum): 0] buff=0;//no -1 as it needs to negative as well
	always @ (posedge clk)
	begin
		if (rst || target_lost)
			buff<=0;
		else if (valid)
			begin
				buff<=(buff+(direction-deadzone) > maxSum) ? maxSum :
				(buff+(direction+deadzone) < - maxSum) ? - maxSum :
				(direction>deadzone) ? buff+(direction-deadzone) :  (direction<-deadzone) ? buff+(direction+deadzone) : buff;
			end
	end
	
	
	assign increment = (ki * buff)>>>shift;
	
	
	
endmodule
	