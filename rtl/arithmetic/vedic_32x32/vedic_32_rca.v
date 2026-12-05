`timescale 1ns / 1ps

// ============================================================
// 32x32 Vedic Multiplier - Optimized RCA Version
// ============================================================

module vedic_32x32_rca (
    input  [31:0] A,
    input  [31:0] B,
    output [63:0] P
);

    wire [15:0] p0, p1, p2, p3;
    wire [16:0] cross;
    wire [63:0] temp;

    // Four 16x16 Vedic multipliers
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

    // p1 + p2
    assign cross = {1'b0, p1} + {1'b0, p2};

    // P = p0 + (p1+p2)<<16 + p3<<32
    assign temp = {48'b0, p0}
                + {31'b0, cross, 16'b0}
                + {p3, 32'b0};

    assign P = temp;

endmodule


// ============================================================
// 16x16 Vedic Multiplier
// ============================================================

module vedic_16x16 (
    input  [15:0] A,
    input  [15:0] B,
    output [31:0] P
);

    // IMPORTANT:
    // Each 8x8 multiplier produces 16 bits
    wire [15:0] p0, p1, p2, p3;

    // p1 + p2 requires 17 bits
    wire [16:0] cross;

    wire [31:0] temp;

    // Four 8x8 Vedic multipliers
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

    // Cross products
    assign cross = {1'b0, p1} + {1'b0, p2};

    // Final combination
    assign temp = {16'b0, p0}
                + {15'b0, cross, 8'b0}
                + {p3, 16'b0};

    assign P = temp;

endmodule


// ============================================================
// 8x8 Vedic Multiplier
// ============================================================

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
// 4x4 Vedic Multiplier
// ============================================================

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