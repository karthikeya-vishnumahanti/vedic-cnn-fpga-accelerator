`timescale 1ns / 1ps

// ============================================================
// POWER-OPTIMIZED 32 x 32 VEDIC MULTIPLIER USING CLA
// ============================================================

module vedic_32x32_cla (
    input  [31:0] A,
    input  [31:0] B,
    output [63:0] P
);

    // --------------------------------------------------------
    // Four 16x16 partial products
    // --------------------------------------------------------
    wire [31:0] p0;
    wire [31:0] p1;
    wire [31:0] p2;
    wire [31:0] p3;

    // --------------------------------------------------------
    // p1 + p2
    // Maximum result = 17 bits
    // --------------------------------------------------------
    wire [32:0] middle_sum;

    // --------------------------------------------------------
    // First major addition
    // p0 + ((p1+p2) << 16)
    // Maximum required width = 49 bits
    // --------------------------------------------------------
    wire [48:0] lower_sum;

    // --------------------------------------------------------
    // Final addition
    // lower_sum + (p3 << 32)
    // --------------------------------------------------------
    wire [63:0] final_p3;

    // --------------------------------------------------------
    // Four 16x16 Vedic multipliers
    // --------------------------------------------------------

    vedic_16x16 v0 (
        .A(A[15:0]),
        .B(B[15:0]),
        .P(p0)
    );

    vedic_16x16 v1 (
        .A(A[31:16]),
        .B(B[15:0]),
        .P(p1)
    );

    vedic_16x16 v2 (
        .A(A[15:0]),
        .B(B[31:16]),
        .P(p2)
    );

    vedic_16x16 v3 (
        .A(A[31:16]),
        .B(B[31:16]),
        .P(p3)
    );

    // --------------------------------------------------------
    // Add the two middle partial products
    // p1 + p2
    // --------------------------------------------------------

    assign middle_sum = {1'b0, p1} + {1'b0, p2};

    // --------------------------------------------------------
    // Add p0 and shifted middle_sum
    //
    // Product equation:
    //
    // P = p0
    //   + (p1 << 16)
    //   + (p2 << 16)
    //   + (p3 << 32)
    //
    // Therefore:
    //
    // lower_sum = p0 + ((p1+p2) << 16)
    // --------------------------------------------------------

    assign lower_sum =
        {17'b0, p0} +
        {middle_sum, 16'b0};

    // --------------------------------------------------------
    // Shift p3 by 32 bits
    // --------------------------------------------------------

    assign final_p3 = {p3, 32'b0};

    // --------------------------------------------------------
    // Final addition
    // --------------------------------------------------------

    assign P = {15'b0, lower_sum} + final_p3;

endmodule


// ============================================================
// 16 x 16 VEDIC MULTIPLIER
// ============================================================

module vedic_16x16 (
    input  [15:0] A,
    input  [15:0] B,
    output [31:0] P
);

    wire [15:0] p0;
    wire [15:0] p1;
    wire [15:0] p2;
    wire [15:0] p3;

    wire [31:0] pp0;
    wire [31:0] pp1;
    wire [31:0] pp2;
    wire [31:0] pp3;

    wire [31:0] s1;
    wire [31:0] s2;

    wire c1;
    wire c2;
    wire c3;

    vedic_8x8 v0 (
        .A(A[7:0]),
        .B(B[7:0]),
        .P(p0)
    );

    vedic_8x8 v1 (
        .A(A[15:8]),
        .B(B[7:0]),
        .P(p1)
    );

    vedic_8x8 v2 (
        .A(A[7:0]),
        .B(B[15:8]),
        .P(p2)
    );

    vedic_8x8 v3 (
        .A(A[15:8]),
        .B(B[15:8]),
        .P(p3)
    );

    assign pp0 = {16'b0, p0};
    assign pp1 = {8'b0, p1, 8'b0};
    assign pp2 = {8'b0, p2, 8'b0};
    assign pp3 = {p3, 16'b0};

    cla_32bit add1 (
        .A(pp0),
        .B(pp1),
        .Cin(1'b0),
        .Sum(s1),
        .Cout(c1)
    );

    cla_32bit add2 (
        .A(s1),
        .B(pp2),
        .Cin(1'b0),
        .Sum(s2),
        .Cout(c2)
    );

    cla_32bit add3 (
        .A(s2),
        .B(pp3),
        .Cin(1'b0),
        .Sum(P),
        .Cout(c3)
    );

endmodule


// ============================================================
// 8 x 8 VEDIC MULTIPLIER
// ============================================================

module vedic_8x8 (
    input  [7:0] A,
    input  [7:0] B,
    output [15:0] P
);

    wire [7:0] p0;
    wire [7:0] p1;
    wire [7:0] p2;
    wire [7:0] p3;

    wire [15:0] pp0;
    wire [15:0] pp1;
    wire [15:0] pp2;
    wire [15:0] pp3;

    wire [15:0] s1;
    wire [15:0] s2;

    wire c1;
    wire c2;
    wire c3;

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

    assign pp0 = {8'b0, p0};
    assign pp1 = {4'b0, p1, 4'b0};
    assign pp2 = {4'b0, p2, 4'b0};
    assign pp3 = {p3, 8'b0};

    cla_16bit add1 (
        .A(pp0),
        .B(pp1),
        .Cin(1'b0),
        .Sum(s1),
        .Cout(c1)
    );

    cla_16bit add2 (
        .A(s1),
        .B(pp2),
        .Cin(1'b0),
        .Sum(s2),
        .Cout(c2)
    );

    cla_16bit add3 (
        .A(s2),
        .B(pp3),
        .Cin(1'b0),
        .Sum(P),
        .Cout(c3)
    );

endmodule


// ============================================================
// 4 x 4 VEDIC MULTIPLIER
// ============================================================

module vedic_4x4 (
    input  [3:0] A,
    input  [3:0] B,
    output [7:0] P
);

    wire [3:0] p0;
    wire [3:0] p1;
    wire [3:0] p2;
    wire [3:0] p3;

    wire [7:0] pp0;
    wire [7:0] pp1;
    wire [7:0] pp2;
    wire [7:0] pp3;

    wire [7:0] s1;
    wire [7:0] s2;

    wire c1;
    wire c2;
    wire c3;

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

    assign pp0 = {4'b0, p0};
    assign pp1 = {2'b0, p1, 2'b0};
    assign pp2 = {2'b0, p2, 2'b0};
    assign pp3 = {p3, 4'b0};

    cla_8bit add1 (
        .A(pp0),
        .B(pp1),
        .Cin(1'b0),
        .Sum(s1),
        .Cout(c1)
    );

    cla_8bit add2 (
        .A(s1),
        .B(pp2),
        .Cin(1'b0),
        .Sum(s2),
        .Cout(c2)
    );

    cla_8bit add3 (
        .A(s2),
        .B(pp3),
        .Cin(1'b0),
        .Sum(P),
        .Cout(c3)
    );

endmodule


// ============================================================
// 2 x 2 VEDIC MULTIPLIER
// ============================================================

module vedic_2x2 (
    input  [1:0] A,
    input  [1:0] B,
    output [3:0] P
);

    wire x0;
    wire x1;
    wire x2;
    wire x3;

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


// ============================================================
// 4-BIT CLA
// ============================================================

module cla_4bit (
    input  [3:0] A,
    input  [3:0] B,
    input        Cin,
    output [3:0] Sum,
    output       Cout
);

    wire [3:0] G;
    wire [3:0] Prop;
    wire [4:0] C;

    assign G    = A & B;
    assign Prop = A ^ B;

    assign C[0] = Cin;

    assign C[1] = G[0] |
                  (Prop[0] & C[0]);

    assign C[2] = G[1] |
                  (Prop[1] & G[0]) |
                  (Prop[1] & Prop[0] & C[0]);

    assign C[3] = G[2] |
                  (Prop[2] & G[1]) |
                  (Prop[2] & Prop[1] & G[0]) |
                  (Prop[2] & Prop[1] & Prop[0] & C[0]);

    assign C[4] = G[3] |
                  (Prop[3] & G[2]) |
                  (Prop[3] & Prop[2] & G[1]) |
                  (Prop[3] & Prop[2] & Prop[1] & G[0]) |
                  (Prop[3] & Prop[2] & Prop[1] & Prop[0] & C[0]);

    assign Sum  = Prop ^ C[3:0];

    assign Cout = C[4];

endmodule


// ============================================================
// 8-BIT CLA
// ============================================================

module cla_8bit (
    input  [7:0] A,
    input  [7:0] B,
    input        Cin,
    output [7:0] Sum,
    output       Cout
);

    wire C4;

    cla_4bit CLA0 (
        .A(A[3:0]),
        .B(B[3:0]),
        .Cin(Cin),
        .Sum(Sum[3:0]),
        .Cout(C4)
    );

    cla_4bit CLA1 (
        .A(A[7:4]),
        .B(B[7:4]),
        .Cin(C4),
        .Sum(Sum[7:4]),
        .Cout(Cout)
    );

endmodule


// ============================================================
// 16-BIT CLA
// ============================================================

module cla_16bit (
    input  [15:0] A,
    input  [15:0] B,
    input         Cin,
    output [15:0] Sum,
    output        Cout
);

    wire C4;
    wire C8;
    wire C12;

    cla_4bit CLA0 (
        .A(A[3:0]),
        .B(B[3:0]),
        .Cin(Cin),
        .Sum(Sum[3:0]),
        .Cout(C4)
    );

    cla_4bit CLA1 (
        .A(A[7:4]),
        .B(B[7:4]),
        .Cin(C4),
        .Sum(Sum[7:4]),
        .Cout(C8)
    );

    cla_4bit CLA2 (
        .A(A[11:8]),
        .B(B[11:8]),
        .Cin(C8),
        .Sum(Sum[11:8]),
        .Cout(C12)
    );

    cla_4bit CLA3 (
        .A(A[15:12]),
        .B(B[15:12]),
        .Cin(C12),
        .Sum(Sum[15:12]),
        .Cout(Cout)
    );

endmodule


// ============================================================
// 32-BIT CLA
// ============================================================

module cla_32bit (
    input  [31:0] A,
    input  [31:0] B,
    input         Cin,
    output [31:0] Sum,
    output        Cout
);

    wire C4;
    wire C8;
    wire C12;
    wire C16;
    wire C20;
    wire C24;
    wire C28;

    cla_4bit CLA0 (
        .A(A[3:0]),
        .B(B[3:0]),
        .Cin(Cin),
        .Sum(Sum[3:0]),
        .Cout(C4)
    );

    cla_4bit CLA1 (
        .A(A[7:4]),
        .B(B[7:4]),
        .Cin(C4),
        .Sum(Sum[7:4]),
        .Cout(C8)
    );

    cla_4bit CLA2 (
        .A(A[11:8]),
        .B(B[11:8]),
        .Cin(C8),
        .Sum(Sum[11:8]),
        .Cout(C12)
    );

    cla_4bit CLA3 (
        .A(A[15:12]),
        .B(B[15:12]),
        .Cin(C12),
        .Sum(Sum[15:12]),
        .Cout(C16)
    );

    cla_4bit CLA4 (
        .A(A[19:16]),
        .B(B[19:16]),
        .Cin(C16),
        .Sum(Sum[19:16]),
        .Cout(C20)
    );

    cla_4bit CLA5 (
        .A(A[23:20]),
        .B(B[23:20]),
        .Cin(C20),
        .Sum(Sum[23:20]),
        .Cout(C24)
    );

    cla_4bit CLA6 (
        .A(A[27:24]),
        .B(B[27:24]),
        .Cin(C24),
        .Sum(Sum[27:24]),
        .Cout(C28)
    );

    cla_4bit CLA7 (
        .A(A[31:28]),
        .B(B[31:28]),
        .Cin(C28),
        .Sum(Sum[31:28]),
        .Cout(Cout)
    );

endmodule