
module d_controller #(
	parameter clk_hz= 50_000_000,
	parameter kd=1,
	parameter shift =1,//kd defaults too 0.5
	parameter max_step_rate=700,
	parameter deadzone=5 //5 pixels
	)
	(input wire clk,
	input signed [10:0] direction,//direction to move in
	input wire target_lost, input wire valid,
	input wire rst,
	output wire signed [21:0] increment);
	
	
	wire signed [10:0]  adjustedDirection;
	assign adjustedDirection = (direction>deadzone) ? direction-deadzone : (direction<-deadzone) ? direction+deadzone : 0;
	
	
	reg signed [10: 0] prev=0;
	reg hasPrev;
	
	always @ (posedge clk)
	begin
		if (rst || target_lost)begin
			prev<=0;
			hasPrev<=0;
		end
		else if (valid) begin
			prev<= adjustedDirection;
			hasPrev<=1;
		end
	end
	
	
	//if its valid we take the current prev before it is updated
	//and substract it from the direction
	reg signed [12: 0] diff;
	always @ (posedge clk)
	begin
		if (rst || target_lost)
			diff<=0;
		else if (valid) begin
			
				diff<= (hasPrev) ? adjustedDirection - prev : 0 ;//current - last, need to make it realtive to the
			
		end
	end
	
	assign increment = (kd*diff) >>> shift;
	
	
endmodule
