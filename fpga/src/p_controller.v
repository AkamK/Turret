
module p_controller #(
	parameter clk_hz= 50_000_000,
	parameter kp=301,
	parameter deadzone=5 //5 pixels
	)
	(input wire clk,
	input signed [10:0] direction,//direction to move in
	input wire target_lost,
	input wire rst,
	output wire signed [21:0] increment);//10 +12
	//this takes in th from the serializer and the computes the kp*e
	
	
	//localparam timeout = (clk_hz/1000) * (timeout_ms);
	
	
	

	//increment = kp* e(t)
	//e(t) = distance from face to deadzone
	
	assign increment = (target_lost) ? 0: (direction>deadzone) ?
								kp* (direction-deadzone) :
							 (direction< -deadzone) ?
								kp* (direction+deadzone): 0;

	
endmodule
