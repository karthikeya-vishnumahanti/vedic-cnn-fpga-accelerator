`timescale 1ns / 1ps
module tb_mac8_cla;

    reg clk = 0;
    reg rst, en;
    reg signed [7:0] A, B;
    wire signed [31:0] acc;

    mac8_cla dut (.clk(clk), .rst(rst), .en(en), .A(A), .B(B), .acc(acc));

    always #5 clk = ~clk;

    integer i;
    reg signed [31:0] expected;
    reg signed [7:0] test_A [0:4];
    reg signed [7:0] test_B [0:4];

    initial begin
        test_A[0]=5;  test_B[0]=3;
        test_A[1]=-4; test_B[1]=6;
        test_A[2]=10; test_B[2]=-2;
        test_A[3]=-7; test_B[3]=-7;
        test_A[4]=100;test_B[4]=100;

        rst=1; en=0; A=0; B=0;
        @(posedge clk); #1;
        @(posedge clk); #1;
        rst=0;

        expected = 0;
        for (i=0; i<5; i=i+1) begin
            A = test_A[i]; B = test_B[i]; en = 1;
            expected = expected + (test_A[i]*test_B[i]);
            @(posedge clk); #1;
        end
        en = 0;
        @(posedge clk); #1;
        @(posedge clk); #1;
        @(posedge clk); #1;

        if (acc === expected)
            $display("PASS: acc = %0d, expected = %0d", acc, expected);
        else
            $display("FAIL: acc = %0d, expected = %0d", acc, expected);
        $finish;
    end

    initial $monitor("t=%0t en=%b A=%0d B=%0d a_reg=%0d b_reg=%0d en_reg=%b acc=%0d",
        $time, en, A, B, dut.a_reg, dut.b_reg, dut.en_reg, acc);
endmodule
