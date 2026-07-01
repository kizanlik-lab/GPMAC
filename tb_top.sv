`timescale 1ns / 1ps

module tb_top ();

    logic clk;
    logic key_0;
    logic uart_rx;
    logic uart_tx;

    parameter CLK_FREQ  = 50_000_000;
    parameter BAUD_RATE = 115200;
    localparam BIT_PERIOD = (1_000_000_000) / BAUD_RATE; 

    top dut (
        .clk(clk),
        .key_0(key_0),
        .uart_rx(uart_rx),
        .uart_tx(uart_tx)
    );

    always begin
        clk = 1'b1; #10; 
        clk = 1'b0; #10;
    end

    logic [7:0] stimulus_mem [0:65535]; 
    logic [7:0] expected_mem [0:65535];
    
    integer stimulus_count = 0;
    integer expected_count = 0;
    
    integer i, j;
    logic [7:0] rx_byte;
    integer errors = 0;
    integer timeout_cnt;

    always @(posedge dut.g1.reg1.start_sys) begin
        $display("\n==================================================");
        $display(">>> [%0t] SUCCESS: START_SYS HARDWARE FLAG TRIGGERED! <<<", $time);
        $display("==================================================\n");
    end

    task send_uart_byte(input [7:0] data);
        begin
            uart_rx = 1'b0; 
            #(BIT_PERIOD);
            
            for (int bit_idx = 0; bit_idx < 8; bit_idx++) begin
                uart_rx = data[bit_idx]; 
                #(BIT_PERIOD);
            end
            
            uart_rx = 1'b1; 
            #(BIT_PERIOD); 
        end
    endtask

    task receive_uart_byte(output [7:0] data);
        begin
            wait (uart_tx == 1'b0);
            #(BIT_PERIOD / 2); 
            
            if (uart_tx !== 1'b0) $display("Framing Error at Start Bit!");
            #(BIT_PERIOD);
            
            for (int bit_idx = 0; bit_idx < 8; bit_idx++) begin
                data[bit_idx] = uart_tx;
                #(BIT_PERIOD);
            end
            
            if (uart_tx !== 1'b1) $display("Framing Error at Stop Bit!");
            #(BIT_PERIOD / 2); 
        end
    endtask

    initial begin
        key_0 = 1'b0;
        uart_rx = 1'b1;
        #100;
        key_0 = 1'b1;
        #100;

        $readmemh("../../testvectors/uart_stimulus.hex", stimulus_mem);
        $readmemh("../../testvectors/uart_expected.hex", expected_mem);

        while (stimulus_mem[stimulus_count] !== 8'hxx) stimulus_count++;
        while (expected_mem[expected_count] !== 8'hxx) expected_count++;
        
        $display("--------------------------------------------------");
        $display("Top Module Simulation Started!");
        $display("Stimulus Payload (Bytes): %0d", stimulus_count);
        $display("Expected Results (Bytes): %0d", expected_count);
        $display("--------------------------------------------------");

        for (i = 0; i < stimulus_count - 8; i++) begin
            send_uart_byte(stimulus_mem[i]);
        end

        $display("[%0t] Data written. Waiting for GPMAC to start...", $time);

        timeout_cnt = 0;
        while (dut.g1.ctrl4.state_reg == 3'b000) begin
            @(posedge clk);
            timeout_cnt++;
            if (timeout_cnt > 500000) begin 
                $display("\n==================================================");
                $display("TIMEOUT ERROR: GPMAC never started!");
                $display("Internal start_sys flag is: %b", dut.g1.reg1.start_sys);
                $display("==================================================\n");
                $stop;
            end
        end
        $display("[%0t] GPMAC started processing!", $time);
        
        timeout_cnt = 0;
        while (dut.g1.ctrl4.state_reg != 3'b000) begin
            @(posedge clk);
            timeout_cnt++;
            if (timeout_cnt > 5000000) begin 
                $display("\n==================================================");
                $display("TIMEOUT ERROR: GPMAC is stuck during execution!");
                $display("Main Ctrl State : %0d", dut.g1.ctrl4.state_reg);
                $display("Mem Ctrl State  : %0d", dut.g1.ctrl3.state_reg);
                $display("==================================================\n");
                $stop;
            end
        end
        $display("[%0t] GPMAC successfully completed!", $time);
        
        #5000; 

        for (j = stimulus_count - 8; j < stimulus_count; j++) begin
            send_uart_byte(stimulus_mem[j]);
        end

        $display("[%0t] Requesting results via UART...", $time);

        for (i = 0; i < expected_count; i++) begin
            receive_uart_byte(rx_byte);
            
            if (rx_byte !== expected_mem[i]) begin
                $display("\n==================================================");
                $display("Error Detected! Index: %0d", i);
                $display("Received: %h", rx_byte);
                $display("Expected: %h", expected_mem[i]);
                $display("==================================================\n");
                errors++;
            end
        end

        $display("--------------------------------------------------");
        $display("Simulation Completed.");
        if (errors == 0)
            $display(">> TEST PASSED: ZERO ERRORS! <<");
        else
            $display(">> TEST FAILED: %0d Errors Found. <<", errors);
        $display("--------------------------------------------------");
        
        $stop;
    end

endmodule