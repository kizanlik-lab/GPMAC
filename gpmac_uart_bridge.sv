module gpmac_uart_bridge (
		input clk, rst,
		
		// UART Transceiver Interface
		input  logic  [7:0] rx_data,
		input  logic        rx_valid,
		output logic  [7:0] tx_data,
		output logic        tx_valid,
		input  logic        tx_ready,
		
		// GPMAC Configuration Bus (32Bit)
		output logic  [3:0] cfg_addr,
	   output logic [31:0] cfg_wdata,
		output logic        cfg_wen,
		input  logic [31:0] cfg_rdata,
		output logic        cfg_ren,
	
		// Dual-Port RAM Interface
		output logic [17:0] ram_addr,
		output logic  [7:0] ram_wdata,
		output logic        ram_wen,
		input  logic  [7:0] ram_rdata
);

		typedef enum logic [4:0] {
				IDLE        = 5'b00000,
				
				// 0x01 Write RAM
				RAM_W_ADDR  = 5'b00001,
				RAM_W_LEN   = 5'b00010,
				RAM_W_DATA  = 5'b00011,
				
				// 0x02 Write Config
				CFG_W_ADDR  = 5'b00100,
				CFG_W_DATA  = 5'b00101,
				CFG_W_DONE  = 5'b00110,
				
				// 0x03 Read RAM
				RAM_R_ADDR  = 5'b00111,
				RAM_R_LEN   = 5'b01000,
				RAM_R_FETCH = 5'b01001,
				RAM_R_WAIT  = 5'b01010,
				RAM_R_SEND  = 5'b01011,
				
				// 0x04 Read Config
				CFG_R_ADDR     = 5'b01100,
				CFG_R_WAIT     = 5'b01101,
				CFG_R_LOAD     = 5'b01110,
				CFG_R_SEND     = 5'b01111,
				CFG_R_TX_WAIT  = 5'b10000
		} state_t; 
		
		state_t state;
		
		logic  [1:0] byte_cnt;
		logic [31:0] payload_len;
		logic [23:0] current_ram_addr;
		logic [31:0] temp_data32;
		
		always_ff @ (posedge clk, posedge rst) begin
				if (rst) begin
						state 			  <= IDLE;
						cfg_wen 			  <= 1'b0;
						cfg_ren 			  <= 1'b0;
						ram_wen 			  <= 1'b0;
						tx_valid		     <= 1'b0;
						byte_cnt 		  <= 2'b00;
						payload_len 	  <= 32'd0;
						current_ram_addr <= 24'd0;
						temp_data32      <= 32'd0;
						cfg_addr 		  <= 4'd0;
						cfg_wdata 		  <= 32'd0;
						ram_addr 		  <= 18'd0;
						ram_wdata 		  <= 8'd0;
						tx_data 		     <= 8'd0;	
				end else begin
						cfg_wen 			  <= 1'b0;
						cfg_ren 			  <= 1'b0;
						ram_wen 			  <= 1'b0;
						tx_valid		     <= 1'b0;
						
						case (state)
								IDLE : begin
										byte_cnt <= 2'b00;
										if (rx_valid) begin
												if (rx_data == 8'h01) state <= RAM_W_ADDR;
												if (rx_data == 8'h02) state <= CFG_W_ADDR;
												if (rx_data == 8'h03) state <= RAM_R_ADDR;
												if (rx_data == 8'h04) state <= CFG_R_ADDR;
										end
								end
								 
								// 0x01 WRITE RAM (8-BIT)
								RAM_W_ADDR : begin
										if (rx_valid) begin
												current_ram_addr <= {rx_data , current_ram_addr [23:8]};
												if (byte_cnt == 2'b10) begin
														byte_cnt <= 2'b00;
														state <= RAM_W_LEN;
												end else begin
														byte_cnt <= byte_cnt + 2'b01;
												end
										end
								end
								
								RAM_W_LEN : begin
										if (rx_valid) begin
												payload_len <= {rx_data, payload_len[31:8]};
												if (byte_cnt == 2'b11) begin
														byte_cnt <= 2'b00;
														state <= ({rx_data, payload_len[31:8]} > 0) ? RAM_W_DATA : IDLE;
												end else begin
														byte_cnt <= byte_cnt + 2'b01;
												end
										end
								end
						
								RAM_W_DATA : begin
										if (rx_valid) begin
												ram_addr  <= current_ram_addr[17:0];
												ram_wdata <= rx_data;
												ram_wen   <= 1'b1;
												
												current_ram_addr <= current_ram_addr + 24'd1;
												payload_len      <= payload_len - 32'd1;
												
												if (payload_len == 32'd1) begin
														state <= IDLE;
												end
										end
								end
								
								// 0x02 WRITE CFG (32-BIT)
								CFG_W_ADDR : begin
										if (rx_valid) begin
												cfg_addr <= rx_data[3:0];
												byte_cnt <= 2'b00;
												state    <= CFG_W_DATA;
										end
								end
								
								CFG_W_DATA : begin
										if (rx_valid) begin
												temp_data32 <= {rx_data, temp_data32[31:8]};
												if (byte_cnt == 2'b11) begin
														state <= CFG_W_DONE;
												end else begin
														byte_cnt <= byte_cnt + 2'b01;
												end
										end
								end
								
								CFG_W_DONE : begin
										cfg_wdata <= temp_data32;
										cfg_wen   <= 1'b1;
										state     <= IDLE;
								end
								
								// 0x03 READ RAM (8-BIT)
								RAM_R_ADDR : begin
										if (rx_valid) begin
												current_ram_addr <= {rx_data, current_ram_addr[23:8]};
												if (byte_cnt == 2'b10) begin
														byte_cnt <= 2'b00;
														state    <= RAM_R_LEN;
												end else begin
														byte_cnt <= byte_cnt + 2'b01;
												end
										end
								end
								
								RAM_R_LEN : begin
										if (rx_valid) begin
												payload_len <= {rx_data, payload_len[31:8]};
												if (byte_cnt == 2'b11) begin
														byte_cnt <= 2'b00;
														state <= ({rx_data, payload_len[31:8]} > 0) ? RAM_R_FETCH : IDLE;
												end else begin
														byte_cnt <= byte_cnt + 2'b01;
												end
										end
								end
								
								RAM_R_FETCH : begin
										ram_addr <= current_ram_addr[17:0];
										state    <= RAM_R_WAIT;
								end
								
								RAM_R_WAIT : begin
										state <= RAM_R_SEND;
								end
								
								RAM_R_SEND : begin
										if (tx_ready) begin
												tx_data <= ram_rdata;
												tx_valid <= 1'b1;
												
												current_ram_addr <= current_ram_addr + 24'd1;
												payload_len      <= payload_len - 32'd1;
												
												if (payload_len == 32'd1) begin
														state <= IDLE;
												end else begin
														state <= RAM_R_FETCH;
												end
										end
								end
								
								// 0x04 READ CFG (32-BIT)
								CFG_R_ADDR : begin
										if (rx_valid) begin
												cfg_addr <= rx_data[3:0];
												cfg_ren  <= 1'b1;
												state    <= CFG_R_WAIT;
										end
								end
								
								CFG_R_WAIT : begin
										state <= CFG_R_LOAD;
								end
								
								CFG_R_LOAD : begin
										temp_data32 <= cfg_rdata;
										byte_cnt    <= 2'b00;
										state       <= CFG_R_SEND;
								end
								
								CFG_R_SEND : begin
										if (tx_ready) begin
												tx_data  <= temp_data32[7:0];
												tx_valid <= 1'b1;
												state    <= CFG_R_TX_WAIT;
										end
								end
								
								CFG_R_TX_WAIT : begin
										if (tx_ready) begin
												temp_data32 <= {8'h00, temp_data32[31:8]};
												
												if (byte_cnt == 2'b11) begin
														state <= IDLE;
												end else begin
														byte_cnt <= byte_cnt + 2'b1;
														state    <= CFG_R_SEND;
												end
										end		
								end
								
								default : state <= IDLE;
						endcase			
				end
		end
endmodule