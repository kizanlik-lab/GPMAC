module main_controller (
		input  logic	    clk, rst,
		
		// System Configuration & Start
		input  logic       start_sys,
		input  logic [3:0] filter_size,
		input  logic [1:0] stride,
		output logic [4:0] tiles,
		
		// Status Flags (Inputs from Sub-Modules)
		input  logic       mem_block_loaded,
		input  logic       mem_weight_loaded,
		input  logic	    mem_result_done,
		input  logic       mem_image_done,
		input  logic       windowing_done,
		
		// Image Parameters
		input  logic [9:0] global_width,
		input  logic [9:0] global_height,
		input  logic [9:0] current_abs_x,
		input  logic [9:0] current_abs_y,

		// Sub-Module Control (Outputs to Sub-Modules)
		output logic       mem_req_block,
		output logic       mem_req_weight,
		output logic       window_ctrl_en,
		output logic [9:0] window_offset,
		
		// System Status Outputs
		output logic       sys_busy,
		output logic       sys_done
);
		
		typedef enum logic [2:0] {
				IDLE              = 3'b000,
				WAIT_MEM_WEIGHT   = 3'b001,
				REQ_MEM_DATA      = 3'b010,
				WAIT_MEM_DATA     = 3'b011,
				START_WINDOW_CTRL = 3'b100,
				WAIT_WINDOW_CTRL  = 3'b101,
				WAIT_MEM_RESULT   = 3'b110,
				UPDATE_COORDS     = 3'b111
		} state_t;
		
		state_t state_reg, state_next;
		
		logic [5:0] global_x, global_y;
		
		assign sys_busy = (state_reg != IDLE);
		
		always_comb begin
				case (filter_size)
						4'd3    : tiles = 5'd1;
						4'd4    : tiles = 5'd4;
						4'd5    : tiles = 5'd4;
						4'd6    : tiles = 5'd4;
						4'd7    : tiles = 5'd9;
						4'd8    : tiles = 5'd9;
						4'd9    : tiles = 5'd9;
						4'd10   : tiles = 5'd16;
						4'd11   : tiles = 5'd16;
						default : tiles = 5'd0;
				endcase
		end
		
		logic [9:0] latched_abs_x, latched_abs_y;

		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						latched_abs_x <= 10'd0;
						latched_abs_y <= 10'd0;
				end else if (state_reg == WAIT_MEM_DATA && mem_block_loaded) begin
						latched_abs_x <= current_abs_x;
						latched_abs_y <= current_abs_y;
				end
		end

		logic valid_window;

		assign valid_window = ((latched_abs_x + {4'd0, global_x} + {6'd0, filter_size}) <= global_width) &&
									 ((latched_abs_y + {4'd0, global_y} + {6'd0, filter_size}) <= global_height);
		
		// LATCHED STATUS FLAG
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						sys_done <= 1'b0;
				end else begin
						if (state_reg == IDLE && start_sys) begin
								sys_done <= 1'b0;
						end else if (state_reg == WAIT_MEM_DATA && mem_image_done) begin
								sys_done <= 1'b1;
						end
				end
		end
		
		// STATE REGISTER
		always_ff @(posedge clk, posedge rst) begin
				if (rst)
						state_reg <= IDLE;
				else
						state_reg <= state_next;	
		end
		
		// NEXT STATE & OUTPUT LOGIC
		always_comb begin
				state_next     = state_reg;
				mem_req_block  = 1'b0;
				mem_req_weight = 1'b0;
				window_ctrl_en = 1'b0;
				window_offset  = 10'b0;
				
				case (state_reg)
						IDLE : begin
								if (start_sys) begin
										mem_req_weight = 1'b1;
										state_next     = WAIT_MEM_WEIGHT;
								end
						end
						
						WAIT_MEM_WEIGHT : begin
								if (mem_weight_loaded) begin
										state_next = REQ_MEM_DATA;
								end
						end
						
						REQ_MEM_DATA : begin
								mem_req_block = 1'b1;
								state_next = WAIT_MEM_DATA;
						end
						
						WAIT_MEM_DATA : begin
								if (mem_image_done) begin
										state_next = IDLE;
								end else if (mem_block_loaded) begin
										state_next = START_WINDOW_CTRL;
								end
						end
						
						START_WINDOW_CTRL : begin
								if (valid_window) begin
										window_offset  = global_x + (global_y << 5);
										window_ctrl_en = 1'b1;
										state_next     = WAIT_WINDOW_CTRL;
								end else begin
										state_next     = UPDATE_COORDS;
								end
						end
						
						WAIT_WINDOW_CTRL : begin
								if (windowing_done) state_next = WAIT_MEM_RESULT;
						end
						
						WAIT_MEM_RESULT : begin
								if (mem_result_done) state_next = UPDATE_COORDS;
						end
						
						UPDATE_COORDS : begin
								if (global_x + stride > (32 - filter_size)) begin
										if (global_y + stride > (32 - filter_size)) begin
												mem_req_block = 1'b1;
												state_next    = WAIT_MEM_DATA;
										end else begin
												state_next    = START_WINDOW_CTRL;
										end
								end else begin
										state_next    = START_WINDOW_CTRL;
								end
						end
						
						default : state_next = IDLE;
				endcase
		end
		
		// COUNTERS
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						global_x   <= 6'd0;
						global_y   <= 6'd0;
				end else begin
						if (state_reg == IDLE) begin
								global_x   <= 6'd0;
								global_y   <= 6'd0;
						end else if (state_reg == UPDATE_COORDS) begin
								if (global_x + stride > (32 - filter_size)) begin
										global_x <= 6'd0;
										if (global_y + stride > (32 - filter_size)) begin
												global_y   <= 6'd0;
										end else begin
												global_y <= global_y + stride;
										end
								end else begin
										global_x <= global_x + stride;
								end
						end
				end
		end
endmodule