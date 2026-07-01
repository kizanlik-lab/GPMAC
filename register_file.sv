module register_file (
		input  logic        clk, rst,

		// Configuration Bus Interface
		input  logic  [3:0] cfg_addr,
		input  logic [31:0] cfg_wdata,
		input  logic        cfg_wen,
		output logic [31:0] cfg_rdata,
		input  logic        cfg_ren,
	
		// System Status Signals
		input  logic        sys_busy,
		input  logic        sys_done,
		
		// System Control & Config
		output logic        start_sys,
		output logic  [3:0] filter_size,
		output logic  [1:0] stride,
		output logic  [1:0] opcode,
		output logic        sature_en,
		output logic        relu_en,
		output logic  [3:0] shift_amount,
		output logic  [7:0] bias,
		
		// Memory & Dimensions
		output logic  [9:0] global_width,
		output logic  [9:0] global_height,
		output logic [17:0] base_addr_data,
		output logic [17:0] base_addr_result,
		output logic [17:0] base_addr_weight
);
		logic [31:0] regs [15:0];
		
		// WRITE LOGIC
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						for (int i = 0 ; i < 16 ; i++) regs[i] <= 32'd0;
				end else begin
						if (start_sys) regs[0][0] <= 1'b0;
						regs[1][4] <= sys_busy;
						regs[1][0] <= sys_done;

						if (cfg_wen) begin
								regs[cfg_addr] <= cfg_wdata;
								$display("[%0t] WRITE FROM UART-> Adress: %0d | Data: %0h", $time, cfg_addr, cfg_wdata);
						end
				end
		end
		
		// READ LOGIC
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						cfg_rdata  <= 32'd0;
				end else begin
						if (cfg_ren) begin
								cfg_rdata <= regs[cfg_addr];
						end
				end
		end
		
		// REGISTER-PORT MATCHING
		assign start_sys 			= regs[0][0]; 
		assign filter_size 		= regs[2][3:0];
		assign stride 				= regs[2][5:4];
		assign opcode 				= regs[2][7:6];
		assign shift_amount 		= regs[3][3:0];
		assign sature_en 			= regs[3][4];
		assign relu_en			   = regs[3][5];
		assign bias             = regs[4][7:0];
		assign global_width 		= regs[5][9:0];
		assign global_height 	= regs[6][9:0];
		assign base_addr_data 	= regs[7][17:0];
		assign base_addr_result = regs[8][17:0];
	   assign base_addr_weight = regs[9][17:0];
endmodule