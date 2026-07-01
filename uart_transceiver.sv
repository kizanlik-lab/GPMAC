module uart_transceiver #(
		parameter CLK_FREQ  = 50_000_000,
		parameter BAUD_RATE = 115200
)(
		input logic clk, rst,
		
		// RX PORT
		input  logic       rx,
		output logic [7:0] rx_data,
		output logic       rx_valid,
		
		// TX PORT
		input  logic [7:0] tx_data,
		input  logic       tx_valid,
		output logic       tx_ready,
		output logic       tx
);

		localparam BIT_TIMER_MAX = CLK_FREQ / BAUD_RATE;
		
		// --- UART RECEIVER (RX) ---
		typedef enum logic [1:0] {
				RX_IDLE  = 2'b00,
				RX_START = 2'b01,
				RX_DATA  = 2'b10,
				RX_STOP  = 2'b11
		} rx_state_t;
		
		rx_state_t rx_state;
		
		logic [31:0] rx_timer;
		logic  [2:0] rx_bit_idx;
		logic  [7:0] rx_shift_reg;
		
		// Metastability Prevention
		logic rx_sync_1, rx_sync_2;
		always_ff @(posedge clk) begin
				rx_sync_1 <= rx;
				rx_sync_2 <= rx_sync_1;
		end
		
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						rx_valid <= 1'b0;
						rx_timer <= 32'd0;
						rx_data  <= 8'd0;
						rx_state <= RX_IDLE;
				end else begin
						rx_valid <= 1'b0;
						
						case (rx_state)
								RX_IDLE : begin
										rx_timer <= 32'd0;
										if (rx_sync_2 == 1'b0) begin
												rx_state <= RX_START;
										end
								end
								
								RX_START : begin
										if (rx_timer == BIT_TIMER_MAX/2) begin
												if (rx_sync_2 == 1'b0) begin
														rx_timer   <= 32'd0;
														rx_bit_idx <= 3'b000;
														rx_state   <= RX_DATA;
												end else begin
														rx_state   <= RX_IDLE;
												end
										end else begin
												rx_timer <= rx_timer + 32'd1;
										end
								end
								
								RX_DATA : begin
										if (rx_timer == BIT_TIMER_MAX - 1) begin
												rx_timer <= 32'd0;
												rx_shift_reg[rx_bit_idx] <= rx_sync_2;
												
												if (rx_bit_idx == 3'b111) begin
														rx_state   <= RX_STOP;
												end else begin
														rx_bit_idx <= rx_bit_idx + 3'b001;
												end
										end else begin
												rx_timer   <= rx_timer + 32'd1;
										end
								end
								
								RX_STOP : begin
										if (rx_timer == BIT_TIMER_MAX - 1) begin
												rx_data <= rx_shift_reg;
												rx_valid <= 1'b1;
												rx_state <= RX_IDLE;
										end else begin
												rx_timer <= rx_timer + 32'd1;
										end
								end
								
								default : rx_state <= RX_IDLE;
						endcase
				end	
		end
		
		// ---UART TRANSMITTER (TX)---
		typedef enum logic [1:0] {
				TX_IDLE  = 2'b00,
				TX_START = 2'b01,
				TX_DATA  = 2'b10,
				TX_STOP  = 2'b11
		} tx_state_t;
		
		tx_state_t tx_state;
		
		logic [31:0] tx_timer;
		logic  [2:0] tx_bit_idx;
		logic  [7:0] tx_shift_reg;
		
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						tx       <= 1'b1;
						tx_ready <= 1'b1;
						tx_timer <= 32'd0;
						tx_state <= TX_IDLE;
				end else begin
						case (tx_state)
								TX_IDLE : begin
										tx_ready <= 1'b1;
										tx       <= 1'b1;
										if (tx_valid) begin
												tx_shift_reg <= tx_data;
												tx_ready     <= 1'b0;
												tx_timer     <= 32'd0;
												tx_state     <= TX_START;
										end
								end
								
								TX_START : begin
										tx <= 1'b0;
										if (tx_timer == BIT_TIMER_MAX - 1) begin
												tx_timer   <= 32'd0;
												tx_bit_idx <= 3'b000;
												tx_state   <= TX_DATA;
										end else begin
												tx_timer <= tx_timer + 32'd1;
										end
								end
								
								TX_DATA : begin
										tx <= tx_shift_reg[tx_bit_idx];
										if (tx_timer == BIT_TIMER_MAX - 1) begin
												tx_timer <= 32'd0;
												if (tx_bit_idx == 3'b111) begin
														tx_state   <= TX_STOP;
												end else begin
														tx_bit_idx <= tx_bit_idx + 3'b001;
												end
										end else begin
												tx_timer <= tx_timer + 32'd1;
										end
								end
								
								TX_STOP : begin
										tx <= 1'b1;
										if (tx_timer == BIT_TIMER_MAX - 1) begin
												tx_state <= TX_IDLE;
										end else begin
												tx_timer <= tx_timer + 32'd1;
										end
								end
								
								default : tx_state <= TX_IDLE;
						endcase
				end
		end
endmodule