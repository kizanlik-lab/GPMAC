module window_controller (
		input  logic		  clk, rst,
		
		// Window Control & Configuration (From Main Controller)
		input  logic        window_en,
		input  logic  [9:0] addr_in,
		input  logic  [4:0] tiles,
		output logic        windowing_done,
		
		// BRAM Read Interface
		output logic [10:0] addr_out,
		output logic        bram_rd_en,
		input  logic  [7:0] bram_data_in,
		
		// Tile Cache Write Interface
		output logic [71:0] cache_data_out,
		output logic  [4:0] cache_wr_addr,
		output logic        cache_wr_en,
		
		// Tile Controller Handshake
		input  logic        tiling_done,
		output logic        tile_ctrl_en

);

		typedef enum logic [3:0] {
				IDLE            = 4'b0000,
				FETCH_WEIGHT    = 4'b0001,
				WRITE_WEIGHT    = 4'b0010,
				CHECK_WEIGHT    = 4'b0011,
				INIT_TILE       = 4'b0100,
				FETCH           = 4'b0101,
				WRITE           = 4'b0110,
				CHECK		       = 4'b0111,
				START_TILE_CTRL = 4'b1000,
				WAIT_TILE_CTRL  = 4'b1001,
				DONE            = 4'b1010	
		} state_t;
		
		state_t state_reg, state_next;
		
		logic  [9:0] addr_offset;
      logic  [1:0] tile_x, tile_y;
      logic  [1:0] px_x, px_y;	
      logic  [4:0] addr_cnt;
      logic  [3:0] px_cnt;	
      logic [71:0] temp_72bit;
      logic  [2:0] dim;         		
		
		assign dim = (tiles == 16) ? 3'd4 : (tiles == 9) ? 3'd3 : (tiles == 4) ? 3'd2 : 3'd1;
		
		assign cache_data_out = temp_72bit;
		assign cache_wr_addr  = (state_reg == WRITE_WEIGHT || state_reg == FETCH_WEIGHT || state_reg == CHECK_WEIGHT) ? (5'd16 + addr_cnt) : addr_cnt;
		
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
				tile_ctrl_en   = 1'b0;
				windowing_done = 1'b0;
				cache_wr_en    = 1'b0;
				addr_out       = 11'd0;
				bram_rd_en     = 1'b0;
				
				case (state_reg)
						IDLE : begin
								if (window_en) begin
										state_next  = FETCH_WEIGHT;
								end		
						end
						
						FETCH_WEIGHT : begin
								bram_rd_en = 1'b1;
								addr_out   = 11'd1024 + ((addr_cnt << 3) + addr_cnt) + px_cnt;
								if (px_cnt == 4'd9) begin
										state_next = WRITE_WEIGHT;
								end
						end
						
						WRITE_WEIGHT : begin
								cache_wr_en = 1'b1;
								state_next  = CHECK_WEIGHT;
						end
						
						CHECK_WEIGHT : begin
								if (addr_cnt == tiles) begin
										state_next = INIT_TILE;
								end else begin
										state_next = FETCH_WEIGHT;
								end
						end
				
						INIT_TILE : begin
								state_next = FETCH;
						end
						
						FETCH : begin
								bram_rd_en = 1'b1;
								addr_out   = addr_offset + ((tile_y << 6) + (tile_y << 5)) + 
                                    ((tile_x << 1) + tile_x) + (px_y << 5) + px_x;
											  
								if (px_cnt == 4'd9) begin
										state_next = WRITE;
								end
						end
						
						WRITE : begin
								cache_wr_en = 1'b1;
								state_next = CHECK;
						end
						
						CHECK : begin
								if (addr_cnt == tiles) begin
										state_next = START_TILE_CTRL;
								end else begin
										state_next = FETCH;
								end
						end
						
						START_TILE_CTRL : begin
								tile_ctrl_en = 1'b1;
								state_next   = WAIT_TILE_CTRL;
						end
						
						WAIT_TILE_CTRL : begin
								if (tiling_done) state_next = DONE;
						end
						
						DONE : begin
								windowing_done = 1'b1;
								state_next     = IDLE;
						end
						
						default : state_next = IDLE;
				endcase
		end
		
		// COUNTERS & DATAPATH REGISTERS
		always_ff @(posedge clk, posedge rst) begin
				if(rst) begin
						addr_cnt    <= 5'd0;
						px_cnt      <= 4'd0;
						tile_x      <= 2'd0;
						tile_y      <= 2'd0;
						px_x        <= 2'd0;
						px_y        <= 2'd0;
						temp_72bit  <= 72'd0;
						addr_offset <= 10'd0;
				end else begin
						if (state_reg == IDLE && window_en) begin
								addr_offset <= addr_in;
								addr_cnt    <= 5'd0; 
								tile_x      <= 2'd0;
								tile_y      <= 2'd0;
								px_cnt 		<= 4'd0;
						end else if (state_reg == INIT_TILE) begin
								addr_cnt <= 5'd0;
								px_cnt   <= 4'd0;
								px_x     <= 2'd0;
								px_y     <= 2'd0;
						end else if (state_reg == CHECK_WEIGHT || state_reg == CHECK ) begin
								px_cnt <= 4'd0;
								px_x   <= 2'd0;
								px_y   <= 2'd0;
						end else if (state_reg == FETCH_WEIGHT || state_reg == FETCH) begin
					
								if (px_cnt < 4'd9) begin
										px_cnt <= px_cnt + 4'b1;
										if (state_reg == FETCH) begin
												if (px_x == 2'd2) begin
														px_x <= 2'd0;
														px_y <= px_y + 2'b1;
												end else begin
														px_x <= px_x + 2'b1;
												end
										end
								end
								
								if (px_cnt > 0 && px_cnt <= 4'd9) begin
										temp_72bit <= {temp_72bit[63:0], bram_data_in};
								end
						end else if (state_reg == WRITE_WEIGHT) begin
								addr_cnt <= addr_cnt + 5'd1;
						end else if (state_reg == WRITE) begin
								addr_cnt <= addr_cnt + 5'd1;
								
								if (tile_x == dim - 1) begin
										tile_x <= 2'd0;
										tile_y <= tile_y + 2'd1;
								end else begin
										tile_x <= tile_x + 2'd1;
								end
						end
				end
		end
endmodule	