// ============================================================================
// conv_fsm.v
// Finite State Machine that sequences a single 3x3 spatial convolution.
//
// On `start`, the FSM steps through 9 memory reads (the 3x3 window), driving
// one address per cycle and asserting `mac_en` so the MAC accumulates each
// pixel*weight product. When all 9 taps are done it asserts `done`.
//
// Memory interface assumed synchronous (data valid the cycle after addr).
// ============================================================================

`timescale 1ns / 1ps

module conv_fsm #(
    parameter integer ADDR_WIDTH = 4   // enough to index 9 taps (0..8)
)(
    input  wire                    clk,
    input  wire                    rst_n,
    input  wire                    start,      // pulse to begin a convolution
    output reg  [ADDR_WIDTH-1:0]   pix_addr,   // index into the 3x3 pixel window
    output reg  [ADDR_WIDTH-1:0]   wt_addr,    // index into the 3x3 kernel
    output reg                     mac_clr,    // clear accumulator on first tap
    output reg                     mac_en,     // accumulate this cycle
    output reg                     done        // convolution complete (1-cycle pulse)
);

    // State encoding
    localparam [1:0] S_IDLE = 2'd0,
                     S_LOAD = 2'd1,   // issuing reads + accumulating (9 cycles)
                     S_DONE = 2'd2;

    reg [1:0]            state, next_state;
    reg [ADDR_WIDTH-1:0] count;       // 0..8 tap counter

    localparam integer TAPS = 9;

    // --- Sequential: state + tap counter ---
    always @(posedge clk) begin
        if (!rst_n) begin
            state <= S_IDLE;
            count <= {ADDR_WIDTH{1'b0}};
        end else begin
            state <= next_state;
            if (state == S_LOAD)
                count <= count + 1'b1;
            else
                count <= {ADDR_WIDTH{1'b0}};
        end
    end

    // --- Next-state logic ---
    always @(*) begin
        next_state = state;
        case (state)
            S_IDLE: if (start)               next_state = S_LOAD;
            S_LOAD: if (count == TAPS-1)      next_state = S_DONE;
            S_DONE:                           next_state = S_IDLE;
            default:                          next_state = S_IDLE;
        endcase
    end

    // --- Output / datapath control logic ---
    always @(*) begin
        // safe defaults
        pix_addr = {ADDR_WIDTH{1'b0}};
        wt_addr  = {ADDR_WIDTH{1'b0}};
        mac_clr  = 1'b0;
        mac_en   = 1'b0;
        done     = 1'b0;

        case (state)
            S_LOAD: begin
                pix_addr = count;
                wt_addr  = count;
                mac_en   = 1'b1;
                mac_clr  = (count == 0);   // clear on the first tap of a window
            end
            S_DONE: begin
                done = 1'b1;
            end
            default: ; // S_IDLE: hold defaults
        endcase
    end

endmodule
