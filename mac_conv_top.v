// ============================================================================
// mac_conv_top.v
// Top-level: wires the conv FSM to the MAC engine plus small ROMs that hold
// one 3x3 pixel window and one 3x3 kernel. Produces a single convolved output.
//
// In a full accelerator the pixel ROM would be replaced by a line-buffer /
// SRAM read port; here it is a register file so the design is self-contained
// and directly simulatable.
// ============================================================================

`timescale 1ns / 1ps

module mac_conv_top #(
    parameter integer DATA_WIDTH = 16,
    parameter integer ADDR_WIDTH = 4,
    parameter integer ACC_WIDTH  = 2*DATA_WIDTH + 4
)(
    input  wire                          clk,
    input  wire                          rst_n,
    input  wire                          start,
    output wire signed [ACC_WIDTH-1:0]   conv_out,
    output wire                          done
);

    // --- FSM control signals ---
    wire [ADDR_WIDTH-1:0] pix_addr, wt_addr;
    wire                  mac_clr, mac_en;

    conv_fsm #(.ADDR_WIDTH(ADDR_WIDTH)) u_fsm (
        .clk      (clk),
        .rst_n    (rst_n),
        .start    (start),
        .pix_addr (pix_addr),
        .wt_addr  (wt_addr),
        .mac_clr  (mac_clr),
        .mac_en   (mac_en),
        .done     (done)
    );

    // --- 3x3 pixel window ROM (loadable for test) ---
    reg signed [DATA_WIDTH-1:0] pix_mem [0:8];
    reg signed [DATA_WIDTH-1:0] wt_mem  [0:8];

    wire signed [DATA_WIDTH-1:0] pix_data = pix_mem[pix_addr];
    wire signed [DATA_WIDTH-1:0] wt_data  = wt_mem [wt_addr];

    // --- MAC datapath ---
    mac_engine #(
        .DATA_WIDTH (DATA_WIDTH),
        .ACC_WIDTH  (ACC_WIDTH)
    ) u_mac (
        .clk    (clk),
        .rst_n  (rst_n),
        .en     (mac_en),
        .clr    (mac_clr),
        .a      (pix_data),
        .b      (wt_data),
        .acc    (conv_out),
        .result ()
    );

    // Expose memories for the testbench to preload via hierarchical reference
    // or $readmemh. Default init keeps simulation deterministic.
    integer i;
    initial begin
        for (i = 0; i < 9; i = i + 1) begin
            pix_mem[i] = 0;
            wt_mem[i]  = 0;
        end
    end

endmodule
