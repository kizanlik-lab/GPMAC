module gpmac (
		input  logic clk, rst,
		
		// Memory Bus Interface
		output logic [17:0] mem_addr,
		output logic  [7:0] mem_wdata,
		input  logic  [7:0] mem_rdata,
		output logic        mem_wen,
		
		// Configuration Bus Interface
		input  logic  [3:0] cfg_addr,
		input  logic [31:0] cfg_wdata,
		input  logic        cfg_wen,
		output logic [31:0] cfg_rdata,
		input  logic        cfg_ren
);
		// CORE UNIT SIGNALS
	   logic         [1:0] opcode;
		logic       		  sature_en;
		logic       		  relu_en;
		logic       		  acc_en;
		logic         [3:0] shift_amount;
		logic         [8:0][7:0] tile_to_core_data ;
		logic signed  [8:0][7:0] tile_to_core_weight ;
		logic         [7:0] tile_to_core_bias;
		logic               output_valid;
		logic					  result_out_valid;
		logic         [7:0] result_out;
		
		// TILE CONTROLLER SIGNALS
		logic               tile_ctrl_en;
		logic         [4:0] tile_num;
		logic        [71:0] cache_to_tile_ctrl_data;
		logic signed [71:0] cache_to_tile_ctrl_weight;
		logic         [7:0] reg_file_to_tile_ctrl_bias;
		logic               cache_rd_en;
		logic               tile_ctrl_done;
		logic         [4:0] cache_rd_addr;
		
		// WINDOW CONTROLLER SIGNALS
		logic               window_ctrl_en;
		logic               window_ctrl_done;
		logic        [10:0] bram_rd_addr;
		logic               bram_rd_en;
		logic         [7:0] bram_to_window_ctrl_data_or_weight;
		logic        [71:0] window_ctrl_to_cache_data_or_weight;
		logic         [4:0] cache_wr_addr;
		logic               cache_wr_en;
		logic         [9:0] addr_offset;
		
		// TILE CACHE SIGNALS
		logic         [4:0] cache_rd_waddr;
		
		assign cache_rd_waddr = cache_rd_addr + 5'd16;
		
		// MEMORY CONTROLLER SIGNALS
		logic        mem_req_data;
		logic        mem_req_weight;
		logic  [9:0] global_width;
		logic  [9:0] global_height;
		logic  [3:0] filter_size;
		logic  [1:0] stride;    
		logic [17:0] base_addr_data;
		logic [17:0] base_addr_weight;
		logic [17:0] base_addr_result;
		logic        mem_result_done;
		logic        mem_image_done;
		logic [10:0] bram_wr_addr;
		logic  [7:0] mem_ctrl_to_bram_data_or_weight;
		logic        bram_wr_en;
		logic        mem_bram_loaded;
		logic        mem_weight_loaded;
		logic  [9:0] current_abs_x;
		logic  [9:0] current_abs_y;
		
		
		// MAIN CONTROLLER SIGNALS
		logic        start_sys;
		logic			 sys_busy;
		logic        sys_done;
		
		core_unit c1 (
				.clk(clk),
				.rst(rst),
				.opcode(opcode),
				.sature_en(sature_en),
				.relu_en(relu_en),
				.acc_en(acc_en),
				.shift_amount(shift_amount),
				.data_in(tile_to_core_data),
				.weight_in(tile_to_core_weight),
				.bias_in(tile_to_core_bias),
				.output_valid(output_valid),
				.result_out_valid(result_out_valid),
				.result_out(result_out)
		);
		
		tile_controller ctrl1 (
				.clk(clk),
				.rst(rst),
				.tile_en(tile_ctrl_en),
				.tiles(tile_num),
				.data_in(cache_to_tile_ctrl_data),
				.weight_in(cache_to_tile_ctrl_weight),
				.bias_in(reg_file_to_tile_ctrl_bias),
				.cache_rd_en(cache_rd_en),
				.acc_en(acc_en),
				.output_valid(output_valid),
				.tile_out(tile_to_core_data),
				.tile_wout(tile_to_core_weight),
				.bias_out(tile_to_core_bias),
				.tiling_done(tile_ctrl_done),
				.addr_cnt(cache_rd_addr)
		);
		
		window_controller ctrl2 (
				.clk(clk),
				.rst(rst),
				.window_en(window_ctrl_en),
				.addr_in(addr_offset),
				.tiles(tile_num),
				.windowing_done(window_ctrl_done),
				.addr_out(bram_rd_addr),
				.bram_rd_en(bram_rd_en),
				.bram_data_in(bram_to_window_ctrl_data_or_weight),
				.cache_data_out(window_ctrl_to_cache_data_or_weight),
				.cache_wr_addr(cache_wr_addr),
				.cache_wr_en(cache_wr_en),
				.tiling_done(tile_ctrl_done),
				.tile_ctrl_en(tile_ctrl_en)
		);
		
		tile_cache cache1 (
				.clk(clk),
				.wr_en(cache_wr_en),
				.wr_addr(cache_wr_addr),
				.wr_data(window_ctrl_to_cache_data_or_weight),
				.rd_en_data(cache_rd_en),
				.rd_addr_data(cache_rd_addr),
				.rd_data_out(cache_to_tile_ctrl_data),
				.rd_en_weight(cache_rd_en),
				.rd_addr_weight(cache_rd_waddr),
				.rd_weight_out(cache_to_tile_ctrl_weight)
		);
		
		memory_controller ctrl3 (
				.clk(clk),
				.rst(rst),
				.mem_req_data(mem_req_data),
				.mem_req_weight(mem_req_weight),
				.global_width(global_width),
				.global_height(global_height),
				.filter_size(filter_size),
				.stride(stride),  
				.tiles(tile_num),
				.base_addr_data(base_addr_data),
				.base_addr_weight(base_addr_weight),
				.base_addr_result(base_addr_result),
				.result_in(result_out),
				.result_valid_in(result_out_valid),
				.mem_result_done(mem_result_done),
				.mem_image_done(mem_image_done),
				.mem_addr(mem_addr),
				.mem_wdata(mem_wdata),
				.mem_rdata(mem_rdata),
				.mem_wen(mem_wen),
				.bram_wr_addr(bram_wr_addr),
				.bram_wr_data(mem_ctrl_to_bram_data_or_weight),
				.bram_wr_en(bram_wr_en),
				.mem_bram_loaded(mem_bram_loaded),
				.mem_weight_loaded(mem_weight_loaded),
			   .current_abs_x(current_abs_x),
				.current_abs_y(current_abs_y)	
		);
		
		bram_cache cache2 (
				.clk(clk),
				.wr_en(bram_wr_en),
				.wr_addr(bram_wr_addr),
				.wr_data(mem_ctrl_to_bram_data_or_weight),
				.rd_en(bram_rd_en),
				.rd_addr(bram_rd_addr),
				.rd_data(bram_to_window_ctrl_data_or_weight)
		);
		
		main_controller ctrl4 (
				.clk(clk),
				.rst(rst),
				.start_sys(start_sys),
				.filter_size(filter_size),
				.stride(stride),
				.tiles(tile_num),
				.mem_block_loaded(mem_bram_loaded),
				.mem_weight_loaded(mem_weight_loaded),
				.mem_result_done(mem_result_done),
				.mem_image_done(mem_image_done),
				.windowing_done(window_ctrl_done),
				.global_width(global_width),
				.global_height(global_height),
				.current_abs_x(current_abs_x),
				.current_abs_y(current_abs_y),
				.mem_req_block(mem_req_data),
				.mem_req_weight(mem_req_weight),
				.window_ctrl_en(window_ctrl_en),
				.window_offset(addr_offset),
				.sys_busy(sys_busy),
				.sys_done(sys_done)
		);
		
		register_file reg1(
				.clk(clk),
				.rst(rst),
				.cfg_addr(cfg_addr),
				.cfg_wdata(cfg_wdata),
				.cfg_wen(cfg_wen),
				.cfg_rdata(cfg_rdata),
				.cfg_ren(cfg_ren),
				.sys_busy(sys_busy),
				.sys_done(sys_done),
				.start_sys(start_sys),
				.filter_size(filter_size),
				.stride(stride),
				.opcode(opcode),
				.sature_en(sature_en),
				.relu_en(relu_en),
				.shift_amount(shift_amount),
				.bias(reg_file_to_tile_ctrl_bias),
				.global_width(global_width),
				.global_height(global_height),
				.base_addr_data(base_addr_data),
				.base_addr_result(base_addr_result),
				.base_addr_weight(base_addr_weight)
		);
endmodule