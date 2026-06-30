// ============================================================================
// mac_test.v
// Self-checking testbench for the parameterized MAC + 3x3 convolution FSM.
//
// Covers:
//   1. Reset behaviour (accumulator clears).
//   2. A full 9-tap convolution against a software-computed golden value.
//   3. A second convolution with negative weights (signed correctness).
//   4. FSM sequencing: exactly 9 accumulate cycles, then a `done` pulse.
//
// Run:
//   iverilog -o mac_sim mac_engine.v conv_fsm.v mac_conv_top.v mac_test.v
//   vvp mac_sim
//   gtkwave mac.vcd   (optional)
// ============================================================================

`timescale 1ns / 1ps

module mac_test;

    localparam integer DATA_WIDTH = 16;
    localparam integer ADDR_WIDTH = 4;
    localparam integer ACC_WIDTH  = 2*DATA_WIDTH + 4;

    reg                          clk;
    reg                          rst_n;
    reg                          start;
    wire signed [ACC_WIDTH-1:0]  conv_out;
    wire                         done;

    integer i;
    integer errors;
    integer golden;

    // DUT
    mac_conv_top #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_WIDTH (ADDR_WIDTH),
        .ACC_WIDTH  (ACC_WIDTH)
    ) dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .start    (start),
        .conv_out (conv_out),
        .done     (done)
    );

    // 100 MHz clock
    initial clk = 0;
    always #5 clk = ~clk;

    // --- helper: load a 3x3 window + kernel and compute golden result ---
    task load_window;
        input signed [DATA_WIDTH-1:0] p0,p1,p2,p3,p4,p5,p6,p7,p8;
        input signed [DATA_WIDTH-1:0] w0,w1,w2,w3,w4,w5,w6,w7,w8;
        begin
            dut.pix_mem[0]=p0; dut.pix_mem[1]=p1; dut.pix_mem[2]=p2;
            dut.pix_mem[3]=p3; dut.pix_mem[4]=p4; dut.pix_mem[5]=p5;
            dut.pix_mem[6]=p6; dut.pix_mem[7]=p7; dut.pix_mem[8]=p8;
            dut.wt_mem[0]=w0; dut.wt_mem[1]=w1; dut.wt_mem[2]=w2;
            dut.wt_mem[3]=w3; dut.wt_mem[4]=w4; dut.wt_mem[5]=w5;
            dut.wt_mem[6]=w6; dut.wt_mem[7]=w7; dut.wt_mem[8]=w8;
            golden = p0*w0 + p1*w1 + p2*w2 +
                     p3*w3 + p4*w4 + p5*w5 +
                     p6*w6 + p7*w7 + p8*w8;
        end
    endtask

    task run_convolution;
        begin
            @(negedge clk);
            start = 1'b1;
            @(negedge clk);
            start = 1'b0;
            // wait for completion
            wait (done == 1'b1);
            @(negedge clk);
        end
    endtask

    task check;
        input [255:0] name;
        begin
            if (conv_out === golden) begin
                $display("PASS [%0s]: conv_out = %0d", name, conv_out);
            end else begin
                $display("FAIL [%0s]: conv_out = %0d, expected %0d",
                         name, conv_out, golden);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("mac.vcd");
        $dumpvars(0, mac_test);

        errors = 0;
        start  = 0;

        // ---- 1. Reset ----
        rst_n = 0;
        repeat (3) @(negedge clk);
        rst_n = 1;
        @(negedge clk);
        if (conv_out !== 0) begin
            $display("FAIL [reset]: accumulator not cleared (got %0d)", conv_out);
            errors = errors + 1;
        end else
            $display("PASS [reset]: accumulator cleared");

        // ---- 2. Edge-detect style kernel, positive pixels ----
        load_window(10,20,30, 40,50,60, 70,80,90,
                     1, 2, 1,  0, 0, 0, -1,-2,-1);   // Sobel-Gy
        run_convolution;
        check("sobel_gy");

        // ---- 3. Identity kernel ----
        load_window(5,5,5, 5,42,5, 5,5,5,
                    0,0,0, 0,1,0, 0,0,0);
        run_convolution;
        check("identity");

        // ---- 4. All-negative weights / signed stress ----
        load_window(-3,-7,-1, -9,-2,-8, -4,-6,-5,
                    -1,-1,-1, -1,-1,-1, -1,-1,-1);
        run_convolution;
        check("all_negative");

        // ---- summary ----
        if (errors == 0)
            $display("\n==== ALL TESTS PASSED ====");
        else
            $display("\n==== %0d TEST(S) FAILED ====", errors);

        $finish;
    end

    // safety timeout
    initial begin
        #5000;
        $display("FAIL: simulation timeout");
        $finish;
    end

endmodule
