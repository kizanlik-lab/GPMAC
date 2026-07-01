module tb_core_unit ();

		logic 		 		 clk, rst;
		logic			 [1:0] opcode;
		logic				    sature_en;
		logic              relu_en;
		logic              acc_en;
		logic              output_valid;
		logic 		 [3:0] shift_amount;
		logic 		 [8:0][7:0] data_in ;
		logic signed [8:0][7:0] weight_in ;
		logic signed [7:0] bias_in;
		logic              result_out_valid;
		logic              result_out_valid_expected;
		logic        [7:0] result_out;
		logic 		 [7:0] result_out_expected;
	
		logic [31:0] vectornum, errors;
	
		logic [171:0] testvectors [10000:0];
	
		core_unit dut (
				.clk(clk),
				.rst(rst),
				.opcode(opcode),
				.sature_en(sature_en),
			   .relu_en(relu_en),
				.acc_en(acc_en),
				.output_valid(output_valid),
				.shift_amount(shift_amount),
				.data_in(data_in),
				.weight_in(weight_in),
				.bias_in(bias_in),
				.result_out_valid(result_out_valid),
				.result_out(result_out)
		);	
	
		always begin
				clk = 1; #5; clk=0; #5;
		end
	
		initial begin
				$readmemb("../../testvectors/tv_core_unit.txt", testvectors);
				vectornum = 0;
				errors = 0;
		end
	
		always @(posedge clk) begin
				#1; {rst, opcode, sature_en, relu_en, acc_en, output_valid, shift_amount, data_in, weight_in, bias_in, result_out_valid_expected, result_out_expected} = testvectors[vectornum];
		end
	
		always @(negedge clk) begin
				if (~rst) begin
						if ({result_out_valid, result_out} !== {result_out_valid_expected, result_out_expected}) begin
								$display("Error at vector: %d", vectornum);
								$display("Output: %b_%b (Expected: %b_%b)", result_out_valid, result_out, result_out_valid_expected, result_out_expected);
								errors = errors + 1;
						end
				end
		
				vectornum = vectornum + 1;
		
				if (testvectors[vectornum] === 172'bx) begin
						$display("%d tests completed, %d errors found", vectornum, errors);
						$stop;
				end
		end
endmodule