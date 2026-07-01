`timescale 1ns / 1ps

module tb_gpmac ();

		logic        clk, rst;

		// Configuration Bus Interface
		logic  [3:0] cfg_addr;
		logic [31:0] cfg_wdata;
		logic        cfg_wen;
		logic [31:0] cfg_rdata;
		logic        cfg_ren;
		
		// Memory Bus Interface
		logic [17:0] mem_addr;
		logic  [7:0] mem_wdata;
		logic  [7:0] mem_rdata;
		logic        mem_wen;
		
		// Testing Memory
		logic  [7:0] main_memory [0:1048575];
		logic  [7:0] expected_memory [0:296099];
		
		logic [31:0] write_cnt, errors;
		
		gpmac dut (
		.clk(clk),
		.rst(rst),
		.cfg_addr(cfg_addr),
		.cfg_wdata(cfg_wdata),
		.cfg_wen(cfg_wen),
		.cfg_rdata(cfg_rdata),
		.cfg_ren(cfg_ren),
		.mem_addr(mem_addr),
		.mem_wdata(mem_wdata),
		.mem_rdata(mem_rdata),
		.mem_wen(mem_wen)
		);
		
		// Clock
		
		always begin
				clk = 1; #5; clk = 0; #5; 
		end
		
		// Configuration of Register File
		task cfg_write(input [3:0] addr, input [31:0] data);
				begin
						@(posedge clk);
						cfg_addr  = addr;
						cfg_wdata = data;
						cfg_wen   = 1'b1;
						
						@(posedge clk);
						cfg_wen   = 1'b0;
				end
		endtask
		
		initial begin
				rst       = 1'b1;
				cfg_addr  = 0;
				cfg_wdata = 0;
				cfg_wen   = 0;
				cfg_ren   = 0;
				#50;
				rst = 1'b0;
				#50;
				
				$readmemh("../../testvectors/image_data.txt", main_memory, 32'h0000);
				$readmemh("../../testvectors/weights.txt", main_memory, 32'he100);
				$readmemh("../../testvectors/expected_results.txt", expected_memory);
				
				cfg_write(4'd5, 32'd240); 
            cfg_write(4'd6, 32'd240); 
            cfg_write(4'd7, 32'h0000);
            cfg_write(4'd9, 32'he100);
            cfg_write(4'd8, 32'he124);
            cfg_write(4'd2, 32'h0015);
            cfg_write(4'd3, 32'd0); 
            cfg_write(4'd4, 32'd0); 
            cfg_write(4'd0, 32'h00000001);
				
				wait(dut.reg1.regs[1] == 4'd1);
				
				$display("Simulation completed.");
				$display("Total writes: %d, Errors found: %d", write_cnt, errors);
				$stop;
		end
		
		always_ff @(posedge clk) begin
				mem_rdata <= main_memory[mem_addr];
		end
		
		always_ff @(negedge clk) begin
				if (rst) begin
						write_cnt <= 0;
						errors    <= 0;
				end else begin
						if (mem_wen) begin
								main_memory[mem_addr] <= mem_wdata;
								
								if (mem_wdata !== expected_memory[write_cnt]) begin
										$display("\n==================================================");
										$display("Error Detected");
										$display("Time         : %0t", $time);
										$display("Adress       : %h", mem_addr);
										$display("Result       : %h", mem_wdata);
										$display("Expected     : %h", expected_memory[write_cnt]);
										$display("--------------------------------------------------");
										$display("INTERNAL STATE");
										$display("Main Ctrl - Global X : %0d", dut.ctrl4.global_x);
										$display("Main Ctrl - Global Y : %0d", dut.ctrl4.global_y);
										$display("Mem Ctrl  - Local X  : %0d", dut.ctrl3.local_x);
										$display("Mem Ctrl  - Local Y  : %0d", dut.ctrl3.local_y);
										$display("Mem Ctrl  - Valid PX : %0d", dut.ctrl3.valid_px);
										$display("Mem Ctrl  - State    : %0d", dut.ctrl3.state_reg);
										$display("==================================================\n");
										$stop;
										
										errors = errors + 1;
								end
								
								write_cnt = write_cnt + 1;
						end
				end
		end
endmodule		