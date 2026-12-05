`timescale 1ns / 1ps

// ============================================================
// 32x32 Vedic Multiplier using Carry Save Adder (CSA)
// ============================================================

module vedic_32x32_csa (
    input  [31:0] A,
    input  [31:0] B,
    output [63:0] P
);

    // Four 16x16 partial products
    wire [31:0] p0, p1, p2, p3;

    // Aligned partial products
    wire [63:0] pp0, pp1, pp2, pp3;

    // CSA outputs
    wire [63:0] sum1, carry1;
    wire [63:0] sum2, carry2;

    // Final result
    wire [63:0] final_sum;
    wire final_cout;

    // --------------------------------------------------------
    // Four 16x16 Vedic Multipliers
    // --------------------------------------------------------

    vedic_16x16_csa v0 (
        .A(A[15:0]),
        .B(B[15:0]),
        .P(p0)
    );

    vedic_16x16_csa v1 (
        .A(A[31:16]),
        .B(B[15:0]),
        .P(p1)
    );

    vedic_16x16_csa v2 (
        .A(A[15:0]),
        .B(B[31:16]),
        .P(p2)
    );

    vedic_16x16_csa v3 (
        .A(A[31:16]),
        .B(B[31:16]),
        .P(p3)
    );

    // --------------------------------------------------------
    // Align Partial Products
    //
    // P = p0 + (p1 << 16) + (p2 << 16) + (p3 << 32)
    // --------------------------------------------------------

    assign pp0 = {32'b0, p0};

    assign pp1 = {16'b0, p1, 16'b0};

    assign pp2 = {16'b0, p2, 16'b0};

    assign pp3 = {p3, 32'b0};

    // --------------------------------------------------------
    // CSA Stage 1
    //
    // pp0 + pp1 + pp2
    // --------------------------------------------------------

    csa_64bit csa1 (
        .A(pp0),
        .B(pp1),
        .C(pp2),
        .Sum(sum1),
        .Carry(carry1)
    );

    // --------------------------------------------------------
    // CSA Stage 2
    //
    // sum1 + carry1 + pp3
    // --------------------------------------------------------

    csa_64bit csa2 (
        .A(sum1),
        .B(carry1),
        .C(pp3),
        .Sum(sum2),
        .Carry(carry2)
    );

    // --------------------------------------------------------
    // Final Carry Propagate Addition
    // --------------------------------------------------------

    rca_64bit final_adder (
        .A(sum2),
        .B(carry2),
        .Cin(1'b0),
        .Sum(final_sum),
        .Cout(final_cout)
    );

    assign P = final_sum;

endmodule


// ============================================================
// 16x16 Vedic Multiplier using CSA
// ============================================================

module vedic_16x16_csa (
    input  [15:0] A,
    input  [15:0] B,
    output [31:0] P
);

    // Four 8x8 partial products
    wire [15:0] p0, p1, p2, p3;

    // Aligned partial products
    wire [31:0] pp0, pp1, pp2, pp3;

    // CSA outputs
    wire [31:0] sum1, carry1;
    wire [31:0] sum2, carry2;

    // Final result
    wire [31:0] final_sum;
    wire final_cout;

    // --------------------------------------------------------
    // Four 8x8 Vedic Multipliers
    // --------------------------------------------------------

    vedic_8x8_csa v0 (
        .A(A[7:0]),
        .B(B[7:0]),
        .P(p0)
    );

    vedic_8x8_csa v1 (
        .A(A[15:8]),
        .B(B[7:0]),
        .P(p1)
    );

    vedic_8x8_csa v2 (
        .A(A[7:0]),
        .B(B[15:8]),
        .P(p2)
    );

    vedic_8x8_csa v3 (
        .A(A[15:8]),
        .B(B[15:8]),
        .P(p3)
    );

    // --------------------------------------------------------
    // Align Partial Products
    // --------------------------------------------------------

    assign pp0 = {16'b0, p0};

    assign pp1 = {8'b0, p1, 8'b0};

    assign pp2 = {8'b0, p2, 8'b0};

    assign pp3 = {p3, 16'b0};

    // --------------------------------------------------------
    // CSA Stage 1
    // --------------------------------------------------------

    csa_32bit csa1 (
        .A(pp0),
        .B(pp1),
        .C(pp2),
        .Sum(sum1),
        .Carry(carry1)
    );

    // --------------------------------------------------------
    // CSA Stage 2
    // --------------------------------------------------------

    csa_32bit csa2 (
        .A(sum1),
        .B(carry1),
        .C(pp3),
        .Sum(sum2),
        .Carry(carry2)
    );

    // --------------------------------------------------------
    // Final Carry Propagate Addition
    // --------------------------------------------------------

    rca_32bit final_adder (
        .A(sum2),
        .B(carry2),
        .Cin(1'b0),
        .Sum(final_sum),
        .Cout(final_cout)
    );

    assign P = final_sum;

endmodule


// ============================================================
// 8x8 Vedic Multiplier using CSA
// ============================================================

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


// ============================================================
// 4x4 Vedic Multiplier using CSA
// ============================================================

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


// ============================================================
// 2x2 Vedic Multiplier
// ============================================================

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


// ============================================================
// 64-bit Carry Save Adder
// ============================================================

module csa_64bit (
    input  [63:0] A,
    input  [63:0] B,
    input  [63:0] C,
    output [63:0] Sum,
    output [63:0] Carry
);

    wire [63:0] carry_raw;

    genvar i;

    generate
        for (i = 0; i < 64; i = i + 1) begin : CSA64

            full_adder FA (
                .A(A[i]),
                .B(B[i]),
                .Cin(C[i]),
                .Sum(Sum[i]),
                .Cout(carry_raw[i])
            );

        end
    endgenerate

    // IMPORTANT:
    // Carry generated at bit i belongs to bit i+1.
    // Therefore carry is shifted left by one position.

    assign Carry = {carry_raw[62:0], 1'b0};

endmodule


// ============================================================
// 32-bit Carry Save Adder
// ============================================================

module csa_32bit (
    input  [31:0] A,
    input  [31:0] B,
    input  [31:0] C,
    output [31:0] Sum,
    output [31:0] Carry
);

    wire [31:0] carry_raw;

    genvar i;

    generate
        for (i = 0; i < 32; i = i + 1) begin : CSA32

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

    assign Carry = {carry_raw[30:0], 1'b0};

endmodule


// ============================================================
// 16-bit Carry Save Adder
// ============================================================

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


// ============================================================
// 8-bit Carry Save Adder
// ============================================================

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


// ============================================================
// 64-bit Ripple Carry Adder
// ============================================================

module rca_64bit (
    input  [63:0] A,
    input  [63:0] B,
    input         Cin,
    output [63:0] Sum,
    output        Cout
);

    wire [64:0] C;

    assign C[0] = Cin;

    genvar i;

    generate
        for (i = 0; i < 64; i = i + 1) begin : RCA64

            full_adder FA (
                .A(A[i]),
                .B(B[i]),
                .Cin(C[i]),
                .Sum(Sum[i]),
                .Cout(C[i+1])
            );

        end
    endgenerate

    assign Cout = C[64];

endmodule


// ============================================================
// 32-bit Ripple Carry Adder
// ============================================================

module rca_32bit (
    input  [31:0] A,
    input  [31:0] B,
    input         Cin,
    output [31:0] Sum,
    output        Cout
);

    wire [32:0] C;

    assign C[0] = Cin;

    genvar i;

    generate
        for (i = 0; i < 32; i = i + 1) begin : RCA32

            full_adder FA (
                .A(A[i]),
                .B(B[i]),
                .Cin(C[i]),
                .Sum(Sum[i]),
                .Cout(C[i+1])
            );

        end
    endgenerate

    assign Cout = C[32];

endmodule


// ============================================================
// 16-bit Ripple Carry Adder
// ============================================================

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
// 8-bit Ripple Carry Adder
// ============================================================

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


// ============================================================
// Full Adder
// ============================================================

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