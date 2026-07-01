module tile_controller (
		input  logic        			clk, rst,
		
		// Tile Control & Configuration (From Window Controller)
		input  logic        			tile_en,
		input  logic  			[4:0] tiles,
		
		// Data Input Interface
		input  logic 		  [71:0] data_in,
		input  logic signed [71:0] weight_in,
		input  logic         [7:0] bias_in,
		output logic               cache_rd_en,
		
		// Core Unit Control Interface
		output logic               acc_en,
		output logic               output_valid,
		
		// Core Unit Data Interface
		output logic         [8:0][7:0] tile_out,
		output logic signed  [8:0][7:0] tile_wout,
		output logic         [7:0] bias_out,
		
		// Status & Address Interface
		output logic               tiling_done,
		output logic         [4:0] addr_cnt
);

		typedef enum logic [1:0] {
				IDLE      = 2'b00,
				FEED_CORE = 2'b01,
				WAIT_PIPE = 2'b10,
				DONE      = 2'b11
		} state_t;
		
		state_t state_reg, state_next;
		
		logic [1:0] wait_cnt;
		
		logic feed_q;
		logic acc_en_q;
		logic out_val_q;
		
		// CONTROL SIGNALS PIPELINE
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						feed_q    <= 1'b0;
						acc_en_q  <= 1'b0;
						out_val_q <= 1'b0;
				end else begin
						if (state_reg == FEED_CORE) begin
								feed_q    <= 1'b1;
								acc_en_q  <= (addr_cnt == 5'd0) ? 1'b0 : 1'b1;
								out_val_q <= (addr_cnt == tiles - 1) ? 1'b1 : 1'b0;
						end else begin
								feed_q    <= 1'b0;
								acc_en_q  <= 1'b0;
								out_val_q <= 1'b0;
						end
				end
		end
		
		assign acc_en       = acc_en_q;
		assign output_valid = out_val_q;
		
		// DATAPATH CONTROL TO CORE UNIT
		always_comb begin
				if (feed_q) begin
						for (int i = 0 ; i < 9 ; i++) begin
								tile_out[i]  = data_in [i*8 +: 8];
								tile_wout[i] = $signed(weight_in [i*8 +: 8]);
						end
						
						if (out_val_q) begin
								bias_out = bias_in;
						end else begin
								bias_out = 8'd0;
						end
				end else begin
						for (int i = 0 ; i < 9 ; i++) begin
								tile_out[i]  = 8'd0;
								tile_wout[i] = 8'd0;
						end
						bias_out = 8'd0;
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
				tiling_done    = 1'b0;
				cache_rd_en    = 1'b0;
				
				case(state_reg)
						IDLE : begin
								if (tile_en) begin
										state_next = FEED_CORE;
								end
						end
						
						FEED_CORE : begin
								cache_rd_en   = 1'b1;
								
								if (addr_cnt == tiles - 1) begin
										state_next   = WAIT_PIPE;
								end
						end
						
						WAIT_PIPE : begin
								if (wait_cnt == 2'b11) begin
										state_next   = DONE; 
								end
						end
						
						DONE : begin
								tiling_done = 1'b1;
								state_next  = IDLE;	
						end
						
						default: state_next = IDLE;
				endcase
		end
		
		// COUNTERS
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						addr_cnt <= 5'd0;
						wait_cnt <= 2'd0;
				end else begin
						if (state_reg == IDLE) begin
								addr_cnt <= 5'd0;
								wait_cnt <= 2'd0;
						end else if (state_reg == FEED_CORE) begin
								addr_cnt <= addr_cnt + 5'd1;
						end else if (state_reg == WAIT_PIPE) begin
								wait_cnt <= wait_cnt + 2'd1;
						end		
				end
		end	
endmodule