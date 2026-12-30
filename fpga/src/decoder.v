
module decoder(
	input wire [7:0] bits,
	input wire clk,
	input wire rst,
	input wire rxIRQ,
	output wire rxIRQClear,
	output reg signed [10:0] x_Direction,
	output reg signed [10:0] y_Direction,
	output reg valid);
	
	localparam WAIT_FOR_NEW_LINE = 2'd0, READ_X = 2'd1, READ_Y = 2'd2;
   reg [1:0] state, next_state;
	
	
	
	always @ (posedge clk)
	begin
		if(rst)
			state<=WAIT_FOR_NEW_LINE;
		else
			state<=next_state;
	end
	
	
	always @ (*)
	begin
		next_state=state;
		// if it high we have a valid bit, only then do we process it
		if(rxIRQ)
		begin
			case (state)
				WAIT_FOR_NEW_LINE:
				begin
					if(bits =="\n")
						next_state=READ_X;
				end
				READ_X:
				begin
					if(bits ==",")
						next_state=READ_Y;
					if(bits =="\n")
						next_state=READ_X;
				end
				READ_Y:
				begin
				if(bits =="\n")
						next_state=READ_X;
				if(bits==",")
					next_state=WAIT_FOR_NEW_LINE;
				end
				default:
					next_state = WAIT_FOR_NEW_LINE;
			endcase
		end
	end
		
		//11 bits, goes form -1023,1024
		reg signed [10:0] accumulator=11'b0;
		reg signed [10:0] xDirection=11'b0;
		
		reg negFlag;
		always @ (posedge clk)
		begin
			if(rst)
			begin
				accumulator<=11'b0;
				xDirection<=11'b0;
				negFlag<=1'b0;
			end
			//valid bit
			else if(rxIRQ)
				begin
					//if its a comma or a end character we need to zero out
					// the accumulator
					if (bits =="," || bits =="\n") begin
						accumulator<=11'b0;
						negFlag<=1'b0;
						
						if(state ==READ_X)begin
							xDirection<=accumulator;
						end

					end
					else if (bits =="-")
						negFlag<=1'b1;
					else if (bits>="0" && bits<="9") begin
						if (negFlag)
							accumulator<=accumulator*10 - (bits-"0");
						else
							accumulator<=accumulator*10 + (bits-"0");
					end
				end
		
		end
		
		
		
		always @(posedge clk) begin
			if (rst)
			begin
				valid<=1'b0;
				x_Direction<= 11'b0;     
				y_Direction<= 11'b0;
			end
			else if (state == READ_Y && rxIRQ && bits == "\n") begin
				valid<=1'b1;
				x_Direction<=xDirection;
				y_Direction<=accumulator;
			end
			else
				valid<=1'b0;
		end
		
		assign rxIRQClear = rxIRQ;
		
	
endmodule
