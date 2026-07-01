module bram_cache (
		input  logic 		  clk,

		// Write Interface (DMA)
		input  logic        wr_en,
		input  logic [10:0] wr_addr,
		input  logic  [7:0] wr_data,
		
		// Read Interface (Window Controller)
		input  logic        rd_en,
		input  logic [10:0] rd_addr,
		output logic  [7:0] rd_data
);

		logic [7:0] ram [1167:0];
		
		// WRITE
		always_ff @(posedge clk) begin
				if (wr_en) 
						ram[wr_addr] <= wr_data; 
		end
		
		// READ
		always_ff @(posedge clk) begin
				if (rd_en)
						rd_data <= ram[rd_addr];
		end
endmodule

module tile_cache (
		input clk,
		
		// Write Interface (Window Controller)
		input  logic        wr_en,
		input  logic  [4:0] wr_addr,
		input  logic [71:0] wr_data,
		
		// Read Interface Port 1 (Tile Controller - Data)
		input  logic        rd_en_data,
		input  logic  [4:0] rd_addr_data,
		output logic [71:0] rd_data_out,
		
		// Read Interface Port 2 (Tile Controller - Weight)
		input  logic        rd_en_weight,
		input  logic  [4:0] rd_addr_weight,
		output logic [71:0] rd_weight_out
);

		logic [71:0] ram [31:0];
		
		// WRITE
		always_ff @(posedge clk) begin
				if (wr_en)
						ram[wr_addr] <= wr_data;
		end
		
		// READ FROM PORT 1
		always_ff @(posedge clk) begin
				if (rd_en_data)
						rd_data_out <= ram[rd_addr_data];
		end
		
		// READ FROM PORT 2
		always_ff @(posedge clk) begin
				if (rd_en_weight)
						rd_weight_out <= ram[rd_addr_weight];
		end	
endmodule

module main_ram (
		input  logic        clk,
		
		// UART Bridge Port
		input  logic        u_wen,
		input  logic [17:0] u_addr,
		input  logic  [7:0] u_wdata,
		output logic  [7:0] u_rdata,
		
		// GPMAC Port
		input  logic        g_wen,
		input  logic [17:0] g_addr,
		input  logic  [7:0] g_wdata,
		output logic  [7:0] g_rdata
);
		altsyncram #(
				.operation_mode("BIDIR_DUAL_PORT"),
				.width_a(8),
				.widthad_a(18),
				.numwords_a(262144),
				.outdata_reg_a("UNREGISTERED"),
				.width_b(8),
				.widthad_b(18),
				.numwords_b(262144),
				.outdata_reg_b("UNREGISTERED"),
				.address_reg_b("CLOCK0"),
				.wrcontrol_wraddress_reg_b("CLOCK0"),
				.indata_reg_b("CLOCK0"),
				.ram_block_type("M10K")
		) ram_inst (
				.clock0(clk),
				.wren_a(u_wen),
				.address_a(u_addr),
				.data_a(u_wdata),
				.q_a(u_rdata),
				.wren_b(g_wen),
				.address_b(g_addr),
				.data_b(g_wdata),
				.q_b(g_rdata)
		);
endmodule