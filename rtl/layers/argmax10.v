`timescale 1ns / 1ps
// ============================================================
// Argmax engine: looks at the 10 final logits (one per digit,
// 0-9) coming from FC3, and finds which position holds the
// LARGEST value. That position IS the predicted digit.
//
// No multiplier needed here -- just simple comparators, which
// is why this is cheap in hardware compared to everything
// before it.
//
// Usage: pulse 'load' high for one cycle with 'in_val' set to
// each of the 10 logits in turn (addr 0 through 9). After all
// 10 have been loaded, pulse 'finish' -- 'digit' then holds the
// predicted 0-9 answer and 'valid' goes high.
// ============================================================

module argmax10 (
    input  wire        clk,
    input  wire        rst,
    input  wire        load,        // pulse with each new logit
    input  wire [3:0]  addr,        // which logit (0..9) is on in_val right now
    input  wire signed [31:0] in_val,
    input  wire        finish,      // pulse after all 10 have been loaded
    output reg  [3:0]  digit,       // the predicted digit, 0-9
    output reg         valid
);

    reg signed [31:0] best_val;
    reg [3:0]          best_idx;
    reg                have_any;

    always @(posedge clk) begin
        if (rst) begin
            best_val <= 0;
            best_idx <= 0;
            have_any <= 0;
            digit    <= 0;
            valid    <= 0;
        end else begin
            valid <= 0;
            if (load) begin
                if (!have_any || in_val > best_val) begin
                    best_val <= in_val;
                    best_idx <= addr;
                end
                have_any <= 1;
            end
            if (finish) begin
                digit <= best_idx;
                valid <= 1;
            end
        end
    end

endmodule
