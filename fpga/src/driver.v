
module driver #(
	parameter clk_hz= 50_000_000,
	parameter max_step_rate= 700,
	parameter direction = 1)
	(input wire clk, input wire rst, input wire signed [21:0] increment,
	 output wire [3:0] GPIO);
	
	localparam integer maxMagnitude = ((64'd1 << 32)/clk_hz)*max_step_rate;
	
	wire signedbit;
	wire signed [21:0] magnitude;
	wire signed [21:0] magnitudeCapped;
	assign  signedbit = increment[21];
	assign  magnitude = (increment<0) ? -increment: increment;
	assign  magnitudeCapped = (magnitude> maxMagnitude) ? maxMagnitude : magnitude;
	
	reg signed [32:0] accumulator;
	
	always @(posedge clk)
	begin
		if (rst)
		begin
			accumulator<=0;
		end
		else 
			accumulator<=accumulator[31:0]+magnitudeCapped;
	end
	
	
	reg [2:0] steps= 3'b0;
	always @(posedge clk)
	begin
		if (rst)
			steps<=0;
		else if(accumulator<0)//overflow occured take a step
		begin
			if(direction ==1) // x direction
					steps<= (signedbit) ? steps+1 : steps-1 ;
			else
					steps<= (signedbit) ? steps-1 : steps+1 ;
		end
		
	end
	
	
	
	
	reg [3:0] coils;
	always @(*)
	begin
		case(steps)
			3'd0: coils=4'b0001;
			3'd1: coils=4'b0011;
			3'd2: coils=4'b0010;
			3'd3: coils=4'b0110;
			3'd4: coils=4'b0100;
			3'd5: coils=4'b1100;
			3'd6: coils=4'b1000;
			3'd7: coils=4'b1001;
		endcase
	end
	
	assign GPIO[3:0] = coils;
	
endmodule 