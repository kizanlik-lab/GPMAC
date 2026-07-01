module top (
		input  logic clk, key_0,
		
		input  logic uart_rx,
		output logic uart_tx
);
		// UART SIGNALS
		logic  [7:0] internal_uart_rx;
	   logic  [7:0] internal_uart_tx;
		logic        internal_uart_rx_valid;
		logic        internal_uart_tx_valid;
		logic        internal_uart_tx_ready;
		
		// BRIDGE-RAM MEMORY BUS
		logic [17:0] ram_addr;
		logic  [7:0] ram_wdata;
		logic        ram_wen;
		logic  [7:0] ram_rdata;
		
		// RAM-GPMAC MEMORY BUS
		logic [17:0] mem_addr;
		logic  [7:0] mem_wdata;
		logic  [7:0] mem_rdata;
		logic        mem_wen;
		
		// BRIDGE-GPMAC CONFIGURATION BUS
		logic  [3:0] cfg_addr;
		logic [31:0] cfg_wdata;
		logic        cfg_wen;
		logic [31:0] cfg_rdata;
		logic        cfg_ren;
		
		logic rst;
		assign rst = ~key_0;

		uart_transceiver u1 (
				.clk(clk),
				.rst(rst),
				.rx(uart_rx),
				.rx_data(internal_uart_rx),
				.rx_valid(internal_uart_rx_valid),
				.tx_data(internal_uart_tx),
				.tx_valid(internal_uart_tx_valid),
				.tx_ready(internal_uart_tx_ready),
				.tx(uart_tx)
		);
		
		gpmac_uart_bridge b1 (
				.clk(clk),
				.rst(rst),
				.rx_data(internal_uart_rx),
				.rx_valid(internal_uart_rx_valid),
				.tx_data(internal_uart_tx),
				.tx_valid(internal_uart_tx_valid),
				.tx_ready(internal_uart_tx_ready),
				.cfg_addr(cfg_addr),
				.cfg_wdata(cfg_wdata),
				.cfg_wen(cfg_wen),
				.cfg_rdata(cfg_rdata),
				.cfg_ren(cfg_ren),
				.ram_addr(ram_addr),
				.ram_wdata(ram_wdata),
				.ram_wen(ram_wen),
				.ram_rdata(ram_rdata)
		);
		
		main_ram r1 (
				.clk(clk),
				.u_addr(ram_addr),
				.u_wdata(ram_wdata),
				.u_wen(ram_wen),
				.u_rdata(ram_rdata),
				.g_addr(mem_addr),
				.g_wdata(mem_wdata),
				.g_wen(mem_wen),
				.g_rdata(mem_rdata)
		);
		
		gpmac g1 (
				.clk(clk),
				.rst(rst),
				.mem_addr(mem_addr),
				.mem_wdata(mem_wdata),
				.mem_wen(mem_wen),
				.mem_rdata(mem_rdata),
				.cfg_addr(cfg_addr),
				.cfg_wdata(cfg_wdata),
				.cfg_wen(cfg_wen),
				.cfg_rdata(cfg_rdata),
				.cfg_ren(cfg_ren)
		);
endmodule