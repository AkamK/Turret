
module test #(
	parameter clk_hz= 50_000_000,
	parameter step_hz = 500)
	(input wire clk,
	 output wire [7:0] GPIO);
	
	localparam cyclePerStep = clk_hz/step_hz;
	
	reg [$clog2(cyclePerStep)-1:0] counter= 16'b0;
	//8 stpes, 3 bit number
	reg [2:0] steps= 3'b0;
	always @(posedge clk)
	begin
		if(counter == cyclePerStep-1)
		begin
			counter<=0;
			steps<=steps+ 1'b1;
		end
		else
			counter<=counter+1'b1;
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
	
	assign GPIO[7:4] = coils;
	assign GPIO[3:0] = coils;
	
endmodule 