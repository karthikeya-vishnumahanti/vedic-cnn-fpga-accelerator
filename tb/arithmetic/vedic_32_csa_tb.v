`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 02.09.2026 22:22:08
// Design Name: 
// Module Name: vedic_32_csa_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


`timescale 1ns / 1ps

module tb_vedic_32x32_csa;

    reg  [31:0] A;
    reg  [31:0] B;
    wire [63:0] P;

    vedic_32x32_csa DUT (
        .A(A),
        .B(B),
        .P(P)
    );

    initial begin

        A = 32'd5;
        B = 32'd7;
        #10;

        A = 32'd11;
        B = 32'd13;
        #10;

        A = 32'd100;
        B = 32'd200;
        #10;

        A = 32'd1000;
        B = 32'd2000;
        #10;

        A = 32'h12345678;
        B = 32'h00000002;
        #10;

        A = 32'hFFFFFFFF;
        B = 32'h00000001;
        #10;

        A = 32'hFFFFFFFF;
        B = 32'hFFFFFFFF;
        #10;

        $finish;

    end

endmodule
