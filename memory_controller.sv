module memory_controller (
		input  logic clk, rst,
		
		// Configuration Signals
		input  logic        mem_req_data,
		input  logic        mem_req_weight,
		input  logic  [9:0] global_width,
		input  logic  [9:0] global_height,
		input  logic  [3:0] filter_size,
		input  logic  [1:0] stride,
		input  logic  [4:0] tiles,
		
		// Addresses
		input  logic [17:0] base_addr_data,
		input  logic [17:0] base_addr_weight,
		input  logic [17:0] base_addr_result,
		
		// Core Interface
		input  logic  [7:0] result_in,
		input  logic        result_valid_in,
		output logic        mem_result_done,
		output logic        mem_image_done,
		
		// Memory Bus Interface
		output logic [17:0] mem_addr,
		output logic  [7:0] mem_wdata,
		input  logic  [7:0] mem_rdata,
		output logic        mem_wen,
		
		// BRAM Interface
		output logic [10:0] bram_wr_addr,
		output logic  [7:0] bram_wr_data,
		output logic        bram_wr_en,
		output logic        mem_bram_loaded,
		output logic        mem_weight_loaded,
		output logic  [9:0] current_abs_x,
		output logic  [9:0] current_abs_y
);

		typedef enum logic [3:0] {
				IDLE 			= 4'b0000,
				CALC_ROW 	= 4'b0001,
				READ_REQ		= 4'b0010,
				READ  		= 4'b0011,
				PAD_ROW 		= 4'b0100,
				NEXT_ROW 	= 4'b0101,
				UPDATE_TILE = 4'b0110,
				WRITE_RES   = 4'b0111,
				DONE        = 4'b1000,
				READ_W_REQ  = 4'b1001,
				READ_W      = 4'b1010,
				DONE_W      = 4'b1011,
				DONE_IMAGE  = 4'b1100
		} state_t;

		state_t state_reg, state_next;
		
		logic  [9:0] global_x, global_y;
		logic  [4:0] local_x, local_y;
		logic  [5:0] valid_px;
		logic  [5:0] tile_step;
		logic  [7:0] weight_cnt;
		
		logic [17:0] result_ptr;
		logic  [7:0] result_buffer;
		logic        result_pending;
		
		logic        is_last_block;

		assign tile_step     = 6'd32 - filter_size + {4'b0, stride};
		assign current_abs_x = global_x;
		assign current_abs_y = global_y;
		
		// STATE REGISTER
		always_ff @(posedge clk, posedge rst) begin
				if (rst)
						state_reg <= IDLE;
				else
						state_reg <= state_next;
		end
		
		// NEXT STATE & OUTPUT LOGIC
		always_comb begin
				state_next        = state_reg;
				mem_addr          = 18'd0;
				mem_wdata         = 8'd0;
				mem_wen           = 1'b0;
				bram_wr_en        = 1'b0;
				bram_wr_data      = 8'd0;
				bram_wr_addr      = {local_y, local_x};
				mem_bram_loaded   = 1'b0;
				mem_weight_loaded = 1'b0;
				mem_result_done   = 1'b0;
				mem_image_done    = 1'b0;
				
				case (state_reg)
						IDLE : begin
								if (result_pending) begin
										state_next = WRITE_RES;
								end else if (mem_req_data) begin
										if (is_last_block) begin
												state_next = DONE_IMAGE;
										end else begin
												state_next = CALC_ROW;
										end
								end else if (mem_req_weight) begin
										state_next = READ_W_REQ;
								end
						end
						
						CALC_ROW : begin
								if (global_y + {5'd0, local_y} >= global_height) begin
										state_next = PAD_ROW;
								end else begin
										state_next = READ_REQ;
								end
						end
						
						READ_REQ : begin
								mem_addr   = base_addr_data + ((global_y + local_y) * global_width) + global_x + local_x;
								state_next = READ;
						end
						
						READ : begin								
								bram_wr_en   = 1'b1;
								bram_wr_data = mem_rdata;
								
								if (local_x == valid_px - 1) begin
										if (valid_px < 6'd32) begin
												state_next = PAD_ROW;
										end else begin
												state_next = NEXT_ROW;
										end
								end else begin
										state_next = READ_REQ;
								end
						end
						
						PAD_ROW : begin
								bram_wr_en   = 1'b1;
								bram_wr_data = 8'd0;
								
								if (local_x == 5'd31) begin
										state_next = NEXT_ROW;
								end
						end
						
						NEXT_ROW : begin
								if (local_y == 5'd31) begin
										state_next = UPDATE_TILE;
								end else begin
										state_next = CALC_ROW;
								end
						end
						
						UPDATE_TILE : begin
								mem_bram_loaded = 1'b1;
								state_next      = IDLE;
						end
						
						WRITE_RES : begin
								mem_addr   = base_addr_result + result_ptr;
								mem_wdata  = result_buffer;
								mem_wen    = 1'b1;
								
								state_next = DONE;
						end
						
						DONE : begin
								mem_result_done = 1'b1;
								state_next      = IDLE;
						end
						
						READ_W_REQ : begin
								mem_addr   = base_addr_weight + weight_cnt;
								state_next = READ_W;
						end
								
						READ_W : begin
								bram_wr_en = 1'b1;
								bram_wr_data = mem_rdata;
								bram_wr_addr = 11'd1024 + weight_cnt;
								
								if (weight_cnt == ((tiles << 3) + tiles) - 8'd1) begin
										state_next = DONE_W;
								end else begin
										state_next = READ_W_REQ;
								end
						end
						
						DONE_W : begin
								mem_weight_loaded = 1'b1;
								state_next = IDLE;
						end
						
						DONE_IMAGE : begin
								mem_image_done = 1'b1;
								state_next     = IDLE;
						end
						
						default : state_next = IDLE;
				endcase
		end
		
		// COUNTERS & DATAPATH REGISTERS
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						global_x 		<= 10'd0;
						global_y 		<= 10'd0;
						local_x  		<= 5'd0;
						local_y  		<= 5'd0;
						valid_px 		<= 6'd0;
						weight_cnt 		<= 8'd0;
						result_ptr     <= 18'd0;
						result_buffer  <= 8'd0;
						result_pending <= 1'b0;
						is_last_block  <= 1'b0;
				end else begin
						if (result_valid_in) begin
								result_buffer  <= result_in;
								result_pending <= 1'b1;
						end
				
						case (state_reg)
								IDLE : begin
										local_x    <= 5'd0;
										local_y 	  <= 5'd0;
										weight_cnt <= 8'd0;
										
										if (mem_req_weight) begin
												is_last_block <= 1'b0;
										end
								end
								
								CALC_ROW : begin
										if (global_x + 32 > global_width) begin
												valid_px <= 6'(global_width - global_x);
										end else begin
												valid_px <= 6'd32;
										end
								end
						
								READ : begin
										local_x <= local_x + 5'd1;
								end
								
								PAD_ROW: begin
										local_x <= local_x + 5'd1;
								end
								
								NEXT_ROW : begin
										local_x <= 5'd0;
										local_y <= local_y + 5'd1;
								end
								
								UPDATE_TILE : begin
										if (global_x + tile_step + {6'd0, filter_size} > global_width) begin
												global_x <= 10'd0;
												if (global_y + tile_step + {6'd0, filter_size} > global_height) begin
														global_y      <= 10'd0;
														is_last_block <= 1'b1;
												end else begin
														global_y <= global_y + tile_step;
												end
										end else begin
												global_x <= global_x + tile_step;
										end
								end	
								
								DONE : begin
										result_pending <= 1'b0;
										result_ptr     <= result_ptr + 18'd1;
								end
								
								READ_W : begin
										weight_cnt <= weight_cnt + 8'd1;
								end
						endcase
				end
		end
endmodule