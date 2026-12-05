module vedic_2x2 (
    input  [1:0] A,
    input  [1:0] B,
    output [3:0] P
);

    wire x0, x1, x2, x3;
    wire c1;

    assign x0 = A[0] & B[0];
    assign x1 = A[1] & B[0];
    assign x2 = A[0] & B[1];
    assign x3 = A[1] & B[1];

    assign P[0] = x0;

    assign P[1] = x1 ^ x2;

    assign c1 = x1 & x2;

    assign P[2] = x3 ^ c1;

    assign P[3] = x3 & c1;

endmodule

module vedic_4x4 (
    input  [3:0] A,
    input  [3:0] B,
    output [7:0] P
);

    // Each 2x2 multiplier produces 4 bits
    wire [3:0] p0, p1, p2, p3;

    // Cross-product addition requires 5 bits
    wire [4:0] cross;

    wire [7:0] temp;

    // Four 2x2 Vedic multipliers
    vedic_2x2 v0 (
        .A(A[1:0]),
        .B(B[1:0]),
        .P(p0)
    );

    vedic_2x2 v1 (
        .A(A[3:2]),
        .B(B[1:0]),
        .P(p1)
    );

    vedic_2x2 v2 (
        .A(A[1:0]),
        .B(B[3:2]),
        .P(p2)
    );

    vedic_2x2 v3 (
        .A(A[3:2]),
        .B(B[3:2]),
        .P(p3)
    );

    // Cross products
    assign cross = {1'b0, p1} + {1'b0, p2};

    // Final combination
    assign temp = {4'b0, p0}
                + {3'b0, cross, 2'b0}
                + {p3, 4'b0};

    assign P = temp;

endmodule

module vedic_8x8 (
    input  [7:0] A,
    input  [7:0] B,
    output [15:0] P
);

    // Each 4x4 multiplier produces 8 bits
    wire [7:0] p0, p1, p2, p3;

    // Cross-product addition requires 9 bits
    wire [8:0] cross;

    wire [15:0] temp;

    // Four 4x4 Vedic multipliers
    vedic_4x4 v0 (
        .A(A[3:0]),
        .B(B[3:0]),
        .P(p0)
    );

    vedic_4x4 v1 (
        .A(A[7:4]),
        .B(B[3:0]),
        .P(p1)
    );

    vedic_4x4 v2 (
        .A(A[3:0]),
        .B(B[7:4]),
        .P(p2)
    );

    vedic_4x4 v3 (
        .A(A[7:4]),
        .B(B[7:4]),
        .P(p3)
    );

    // Cross products
    assign cross = {1'b0, p1} + {1'b0, p2};

    // Final combination
    assign temp = {8'b0, p0}
                + {7'b0, cross, 4'b0}
                + {p3, 8'b0};

    assign P = temp;

endmodule

// ============================================================
// Clocked 8x8 signed MAC unit (RCA-based multiplier)
// out = out + (A * B), signed 8-bit inputs (-127..127), 32-bit acc
//
// The underlying Vedic multiplier only does UNSIGNED multiply, so
// this wrapper strips the sign off A and B, multiplies the
// magnitudes, then re-applies the correct sign to the product
// before accumulating (positive*negative = negative, etc).
// ============================================================
module mac8_rca (
    input         clk,
    input         rst,      // synchronous, active-high
    input         en,       // pulse high for one cycle to do a MAC op
    input  signed [7:0]  A,
    input  signed [7:0]  B,
    output reg signed [31:0] acc
);

    reg signed [7:0] a_reg, b_reg;
    reg en_reg;

    // stage 1: register the inputs and the enable
    always @(posedge clk) begin
        if (rst) begin
            a_reg  <= 8'sd0;
            b_reg  <= 8'sd0;
            en_reg <= 1'b0;
        end else begin
            en_reg <= en;
            if (en) begin
                a_reg <= A;
                b_reg <= B;
            end
        end
    end

    // stage 2: strip the sign, get magnitudes (combinational)
    wire sign_a = a_reg[7];
    wire sign_b = b_reg[7];
    wire [7:0] abs_a = sign_a ? (~a_reg + 8'd1) : a_reg;
    wire [7:0] abs_b = sign_b ? (~b_reg + 8'd1) : b_reg;
    wire product_sign = sign_a ^ sign_b;

    // stage 3: the Vedic multiplier itself, on unsigned magnitudes
    wire [15:0] mag_product;
    vedic_8x8 mult_inst (
        .A(abs_a),
        .B(abs_b),
        .P(mag_product)
    );

    // stage 4: re-apply the sign
    wire signed [31:0] signed_product =
        product_sign ? -$signed({16'd0, mag_product})
                      :  $signed({16'd0, mag_product});

    // stage 5: accumulate (uses the registered en from one cycle ago,
    // matching the pipeline latency of the input register above)
    always @(posedge clk) begin
        if (rst)
            acc <= 32'sd0;
        else if (en_reg)
            acc <= acc + signed_product;
    end

endmodule
