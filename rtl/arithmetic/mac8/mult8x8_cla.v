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
// Clocked 8x8 signed MAC unit (CLA-based multiplier)
// out = out + (A * B), signed 8-bit inputs (-127..127), 32-bit acc
//
// The underlying Vedic multiplier only does UNSIGNED multiply, so
// this wrapper strips the sign off A and B, multiplies the
// magnitudes, then re-applies the correct sign to the product
// before accumulating (positive*negative = negative, etc).
// ============================================================
module mac8_cla (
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
