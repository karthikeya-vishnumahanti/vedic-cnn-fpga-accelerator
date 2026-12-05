module vedic_2x2 (
    input  [1:0] A,
    input  [1:0] B,
    output [3:0] P
);

    wire x0, x1, x2, x3;
    wire c1;

    // Partial products
    assign x0 = A[0] & B[0];
    assign x1 = A[1] & B[0];
    assign x2 = A[0] & B[1];
    assign x3 = A[1] & B[1];

    // Product
    assign P[0] = x0;

    assign P[1] = x1 ^ x2;

    assign c1 = x1 & x2;

    assign P[2] = x3 ^ c1;

    assign P[3] = x3 & c1;

endmodule

module vedic_4x4_csa (
    input  [3:0] A,
    input  [3:0] B,
    output [7:0] P
);

    // Four 2x2 partial products
    wire [3:0] p0, p1, p2, p3;

    // Aligned partial products
    wire [7:0] pp0, pp1, pp2, pp3;

    // CSA outputs
    wire [7:0] sum1, carry1;
    wire [7:0] sum2, carry2;

    // Final result
    wire [7:0] final_sum;
    wire final_cout;

    // --------------------------------------------------------
    // Four 2x2 Vedic Multipliers
    // --------------------------------------------------------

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

    // --------------------------------------------------------
    // Align Partial Products
    // --------------------------------------------------------

    assign pp0 = {4'b0, p0};

    assign pp1 = {2'b0, p1, 2'b0};

    assign pp2 = {2'b0, p2, 2'b0};

    assign pp3 = {p3, 4'b0};

    // --------------------------------------------------------
    // CSA Stage 1
    // --------------------------------------------------------

    csa_8bit csa1 (
        .A(pp0),
        .B(pp1),
        .C(pp2),
        .Sum(sum1),
        .Carry(carry1)
    );

    // --------------------------------------------------------
    // CSA Stage 2
    // --------------------------------------------------------

    csa_8bit csa2 (
        .A(sum1),
        .B(carry1),
        .C(pp3),
        .Sum(sum2),
        .Carry(carry2)
    );

    // --------------------------------------------------------
    // Final Carry Propagate Addition
    // --------------------------------------------------------

    rca_8bit final_adder (
        .A(sum2),
        .B(carry2),
        .Cin(1'b0),
        .Sum(final_sum),
        .Cout(final_cout)
    );

    assign P = final_sum;

endmodule

module vedic_8x8_csa (
    input  [7:0] A,
    input  [7:0] B,
    output [15:0] P
);

    // Four 4x4 partial products
    wire [7:0] p0, p1, p2, p3;

    // Aligned partial products
    wire [15:0] pp0, pp1, pp2, pp3;

    // CSA outputs
    wire [15:0] sum1, carry1;
    wire [15:0] sum2, carry2;

    // Final result
    wire [15:0] final_sum;
    wire final_cout;

    // --------------------------------------------------------
    // Four 4x4 Vedic Multipliers
    // --------------------------------------------------------

    vedic_4x4_csa v0 (
        .A(A[3:0]),
        .B(B[3:0]),
        .P(p0)
    );

    vedic_4x4_csa v1 (
        .A(A[7:4]),
        .B(B[3:0]),
        .P(p1)
    );

    vedic_4x4_csa v2 (
        .A(A[3:0]),
        .B(B[7:4]),
        .P(p2)
    );

    vedic_4x4_csa v3 (
        .A(A[7:4]),
        .B(B[7:4]),
        .P(p3)
    );

    // --------------------------------------------------------
    // Align Partial Products
    // --------------------------------------------------------

    assign pp0 = {8'b0, p0};

    assign pp1 = {4'b0, p1, 4'b0};

    assign pp2 = {4'b0, p2, 4'b0};

    assign pp3 = {p3, 8'b0};

    // --------------------------------------------------------
    // CSA Stage 1
    // --------------------------------------------------------

    csa_16bit csa1 (
        .A(pp0),
        .B(pp1),
        .C(pp2),
        .Sum(sum1),
        .Carry(carry1)
    );

    // --------------------------------------------------------
    // CSA Stage 2
    // --------------------------------------------------------

    csa_16bit csa2 (
        .A(sum1),
        .B(carry1),
        .C(pp3),
        .Sum(sum2),
        .Carry(carry2)
    );

    // --------------------------------------------------------
    // Final Carry Propagate Addition
    // --------------------------------------------------------

    rca_16bit final_adder (
        .A(sum2),
        .B(carry2),
        .Cin(1'b0),
        .Sum(final_sum),
        .Cout(final_cout)
    );

    assign P = final_sum;

endmodule

module full_adder (
    input  A,
    input  B,
    input  Cin,
    output Sum,
    output Cout
);

    assign Sum = A ^ B ^ Cin;

    assign Cout = (A & B) |
                  (A & Cin) |
                  (B & Cin);

endmodule

module csa_8bit (
    input  [7:0] A,
    input  [7:0] B,
    input  [7:0] C,
    output [7:0] Sum,
    output [7:0] Carry
);

    wire [7:0] carry_raw;

    genvar i;

    generate
        for (i = 0; i < 8; i = i + 1) begin : CSA8

            full_adder FA (
                .A(A[i]),
                .B(B[i]),
                .Cin(C[i]),
                .Sum(Sum[i]),
                .Cout(carry_raw[i])
            );

        end
    endgenerate

    // Shift carry left by one bit

    assign Carry = {carry_raw[6:0], 1'b0};

endmodule

module csa_16bit (
    input  [15:0] A,
    input  [15:0] B,
    input  [15:0] C,
    output [15:0] Sum,
    output [15:0] Carry
);

    wire [15:0] carry_raw;

    genvar i;

    generate
        for (i = 0; i < 16; i = i + 1) begin : CSA16

            full_adder FA (
                .A(A[i]),
                .B(B[i]),
                .Cin(C[i]),
                .Sum(Sum[i]),
                .Cout(carry_raw[i])
            );

        end
    endgenerate

    // Shift carry left by one bit

    assign Carry = {carry_raw[14:0], 1'b0};

endmodule

module rca_8bit (
    input  [7:0] A,
    input  [7:0] B,
    input        Cin,
    output [7:0] Sum,
    output       Cout
);

    wire [8:0] C;

    assign C[0] = Cin;

    genvar i;

    generate
        for (i = 0; i < 8; i = i + 1) begin : RCA8

            full_adder FA (
                .A(A[i]),
                .B(B[i]),
                .Cin(C[i]),
                .Sum(Sum[i]),
                .Cout(C[i+1])
            );

        end
    endgenerate

    assign Cout = C[8];

endmodule

module rca_16bit (
    input  [15:0] A,
    input  [15:0] B,
    input         Cin,
    output [15:0] Sum,
    output        Cout
);

    wire [16:0] C;

    assign C[0] = Cin;

    genvar i;

    generate
        for (i = 0; i < 16; i = i + 1) begin : RCA16

            full_adder FA (
                .A(A[i]),
                .B(B[i]),
                .Cin(C[i]),
                .Sum(Sum[i]),
                .Cout(C[i+1])
            );

        end
    endgenerate

    assign Cout = C[16];

endmodule

// ============================================================
// Clocked 8x8 signed MAC unit (CSA-based multiplier)
// out = out + (A * B), signed 8-bit inputs (-127..127), 32-bit acc
//
// The underlying Vedic multiplier only does UNSIGNED multiply, so
// this wrapper strips the sign off A and B, multiplies the
// magnitudes, then re-applies the correct sign to the product
// before accumulating (positive*negative = negative, etc).
// ============================================================
module mac8_csa (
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
    vedic_8x8_csa mult_inst (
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
