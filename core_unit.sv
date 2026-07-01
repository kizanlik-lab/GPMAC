module core_unit (
		// System Signals
		input  logic              clk, rst,
		
		// Configuration & Execution Control
		input  logic        [1:0] opcode,
		input  logic              sature_en,
		input  logic              relu_en,
		input  logic              acc_en,
		input  logic        [3:0] shift_amount,
		
		// Data Input Interface (Tile Controller)
		input  logic        [8:0][7:0] data_in ,
		input  logic signed [8:0][7:0] weight_in ,
		input  logic signed [7:0] bias_in,
		
		// Pipeline & Handshake Signals
		input  logic              output_valid,
		output logic              result_out_valid,
		
		// Data Output Interface
		output logic        [7:0] result_out
);

		logic signed [31:0] stg1_reg  [8:0];
		logic signed [31:0] stg1_next [8:0];
		logic signed [31:0] stg2_reg;
		logic signed [31:0] stg2_next;
		logic signed [31:0] acc_reg;
		logic signed [31:0] acc_next;
		
		logic			  [1:0] opcode_stg1;
		logic signed  [7:0] bias_stg1;
		logic 				  acc1_en;
		logic					  acc2_en;
		logic			  [6:0] ctrl_pipe [2:0];
		
		logic signed [31:0] mac_res;
		logic signed [31:0] max_res;
		logic signed [31:0] min_res;
		
		logic signed [31:0] max_1 [3:0];
		logic signed [31:0] max_2 [1:0];
		logic signed [31:0] min_1 [3:0];
		logic signed [31:0] min_2 [1:0];
		
		logic signed [31:0] shifted_value;
		
		logic signed        result_out_valid_next;
		logic signed  [7:0] result_out_next;
		
		// FIRST STAGE
		always_comb begin
				for (int i = 0 ; i < 9 ; i++) begin
						if (opcode == 2'b00) begin
								stg1_next[i] = $signed({1'b0, data_in[i]}) * $signed(weight_in[i]);
						end else begin
								stg1_next[i] = $signed({24'd0, data_in[i]});
						end
				end
		end
		
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						opcode_stg1  <= 2'b00;
						bias_stg1    <= 8'sd0;
						acc1_en      <= 1'b0;
						ctrl_pipe[0] <= 7'd0;
						for (int i = 0; i < 9 ; i++) stg1_reg[i] <= 32'sd0;
				end else begin
						opcode_stg1  <= opcode;
						bias_stg1    <= bias_in;
						acc1_en      <= acc_en;
						ctrl_pipe[0] <= {sature_en, relu_en, output_valid, shift_amount};
						for (int i = 0; i < 9 ; i++) stg1_reg[i] <= stg1_next[i];
				end
		end
		
		// SECOND STAGE
		assign mac_res = stg1_reg[0] + stg1_reg[1] + stg1_reg[2] +
                       stg1_reg[3] + stg1_reg[4] + stg1_reg[5] +
                       stg1_reg[6] + stg1_reg[7] + stg1_reg[8] + 
                       $signed(bias_stg1);
							  
		assign max_1[0] = (stg1_reg[0] > stg1_reg[1]) ? stg1_reg[0] : stg1_reg[1];
		assign max_1[1] = (stg1_reg[2] > stg1_reg[3]) ? stg1_reg[2] : stg1_reg[3];
		assign max_1[2] = (stg1_reg[4] > stg1_reg[5]) ? stg1_reg[4] : stg1_reg[5];
		assign max_1[3] = (stg1_reg[6] > stg1_reg[7]) ? stg1_reg[6] : stg1_reg[7];
		assign max_2[0] = (max_1[0] > max_1[1]) ? max_1[0] : max_1[1];
		assign max_2[1] = (max_1[2] > max_1[3]) ? max_1[2] : max_1[3];
		assign max_res  = (max_2[0] > max_2[1]) ? ((max_2[0] > stg1_reg[8]) ? max_2[0] : stg1_reg[8]) : ((max_2[1] > stg1_reg[8]) ? max_2[1] : stg1_reg[8]);

		assign min_1[0] = (stg1_reg[0] < stg1_reg[1]) ? stg1_reg[0] : stg1_reg[1];
		assign min_1[1] = (stg1_reg[2] < stg1_reg[3]) ? stg1_reg[2] : stg1_reg[3];
		assign min_1[2] = (stg1_reg[4] < stg1_reg[5]) ? stg1_reg[4] : stg1_reg[5];
		assign min_1[3] = (stg1_reg[6] < stg1_reg[7]) ? stg1_reg[6] : stg1_reg[7];
		assign min_2[0] = (min_1[0] < min_1[1]) ? min_1[0] : min_1[1];
		assign min_2[1] = (min_1[2] < min_1[3]) ? min_1[2] : min_1[3];
		assign min_res  = (min_2[0] < min_2[1]) ? ((min_2[0] < stg1_reg[8]) ? min_2[0] : stg1_reg[8]) : ((min_2[1] < stg1_reg[8]) ? min_2[1] : stg1_reg[8]);
		
		always_comb begin
				case (opcode_stg1)
						2'b00   : stg2_next = mac_res;
						2'b01   : stg2_next = max_res;
						2'b10   : stg2_next = min_res;
						default : stg2_next = 32'sd0;
				endcase
		end
		
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						stg2_reg     <= 32'sd0;
						acc2_en      <= 1'b0;
						ctrl_pipe[1] <= 7'd0;
 				end else begin
						stg2_reg     <= stg2_next;
						acc2_en      <= acc1_en;
						ctrl_pipe[1] <= ctrl_pipe[0];
				end
		end
				
		// THIRD STAGE
		always_comb begin
				if (acc2_en)
						acc_next = acc_reg + stg2_reg;
				else
						acc_next = stg2_reg;
		end
		
		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						acc_reg      <= 32'sd0;
						ctrl_pipe[2] <= 7'd0;
				end else begin
						acc_reg      <= acc_next;
						ctrl_pipe[2] <= ctrl_pipe[1];
				end
		end
		
		assign shifted_value = $signed(acc_reg) >>> ctrl_pipe[2][3:0];
		
		// FOURTH STAGE
		always_comb begin
				result_out_valid_next = ctrl_pipe[2][4];
				if (ctrl_pipe[2][4]) begin
						if (ctrl_pipe[2][5] && $signed(shifted_value) < 0) begin
								result_out_next = 8'd0;
						end else if (ctrl_pipe[2][6]) begin
								if ($signed(shifted_value) < 32'sd0)        result_out_next = 8'd0;
								else if ($signed(shifted_value) > 32'sd255) result_out_next = 8'd255;
								else                               result_out_next = shifted_value[7:0];
						end else begin
								result_out_next = shifted_value[7:0];
						end
				end else begin
						result_out_next = 8'd0;
				end
		end

		always_ff @(posedge clk, posedge rst) begin
				if (rst) begin
						result_out       <= 8'd0;
						result_out_valid <= 1'b0;
				end else begin
						result_out       <= result_out_next;
						result_out_valid <= result_out_valid_next;
				end
		end
endmodule