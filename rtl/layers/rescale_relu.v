`timescale 1ns / 1ps
// ============================================================
// Rescale + ReLU circuit.
//
// Every conv/FC layer's raw output is a big number (like 108,275)
// but the NEXT layer needs a small 0-127 number, same as a pixel.
// This circuit does that shrink, the same way real hardware has
// to: ReLU first (negative numbers become 0), then multiply by
// a fixed-point version of the layer's own trained "scale"
// number, then keep only the top 8 bits worth of size.
//
// Real hardware can't multiply by a decimal like 0.00546687
// directly -- so that number gets converted ahead of time into
// a whole number called SCALE_Q16 (fixed-point: "Q16" means the
// last 16 bits represent the fractional part). This is a
// standard, common technique in real hardware, not a shortcut.
// ============================================================

module rescale_relu #(
    parameter SCALE_Q16 = 358   // fixed-point scale, one per layer
) (
    input  wire signed [31:0] raw_in,
    output wire [7:0] q_out
);

    // ReLU: negative numbers (sign bit set) become 0
    wire signed [31:0] relu_val = raw_in[31] ? 32'sd0 : raw_in;

    // multiply by the fixed-point scale (wide enough to never overflow)
    wire signed [63:0] product = relu_val * SCALE_Q16;

    // "divide" by 65536 by just dropping the low 16 bits (the Q16 point)
    wire signed [47:0] shifted = product[63:16];

    // clip to the 0-127 range (int8, non-negative since ReLU already applied)
    assign q_out = (shifted > 127) ? 8'd127 : shifted[7:0];

endmodule
