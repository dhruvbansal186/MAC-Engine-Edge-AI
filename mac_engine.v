// ============================================================================
// mac_engine.v
// Parameterized synchronous Multiply-Accumulate (MAC) unit
//
// Computes acc = acc + (a * b) on each enabled clock edge.
// Width is parameterized so the same module serves 8/16/32-bit datapaths.
// Signed arithmetic by default (typical for image/DSP coefficients).
// ============================================================================

`timescale 1ns / 1ps

module mac_engine #(
    parameter integer DATA_WIDTH = 16,                 // operand width
    parameter integer ACC_WIDTH  = 2*DATA_WIDTH + 4    // guard bits for 9 adds
)(
    input  wire                          clk,
    input  wire                          rst_n,   // active-low synchronous reset
    input  wire                          en,      // accumulate enable (one MAC per cycle)
    input  wire                          clr,     // clear accumulator (start new convolution)
    input  wire signed [DATA_WIDTH-1:0]  a,       // pixel
    input  wire signed [DATA_WIDTH-1:0]  b,       // weight / kernel tap
    output reg  signed [ACC_WIDTH-1:0]   acc,     // running accumulator
    output wire signed [ACC_WIDTH-1:0]   result   // combinational view of acc
);

    // Full-precision product, sign-extended to the accumulator width.
    wire signed [2*DATA_WIDTH-1:0] product = a * b;

    always @(posedge clk) begin
        if (!rst_n) begin
            acc <= {ACC_WIDTH{1'b0}};
        end else if (clr) begin
            // Clear at the start of a new output pixel; optionally seed first MAC.
            acc <= en ? $signed(product) : {ACC_WIDTH{1'b0}};
        end else if (en) begin
            acc <= acc + $signed(product);
        end
    end

    assign result = acc;

endmodule
