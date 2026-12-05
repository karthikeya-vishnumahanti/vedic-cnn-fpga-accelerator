`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 06.09.2026 13:30:27
// Design Name: 
// Module Name: vedic_32_rca_mac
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

// ============================================================
// 32-bit Vedic MAC
// 32x32 Vedic RCA Multiplier + 64-bit Accumulator
//
// Operation:
//     ACC <= ACC + (A * B)
//
// Inputs:
//     A      : 32-bit multiplicand
//     B      : 32-bit multiplier
//     clk    : Clock
//     reset  : Synchronous active-high reset
//     enable : Enables accumulation
//
// Output:
//     acc_out : 64-bit accumulated result
// ============================================================

module vedic_32_mac (
    input  wire        clk,
    input  wire        reset,
    input  wire        enable,
    input  wire [31:0] A,
    input  wire [31:0] B,
    output reg  [63:0] acc_out
);

    // 64-bit output from the Vedic multiplier
    wire [63:0] product;

    // --------------------------------------------------------
    // Your existing 32x32 Vedic RCA multiplier
    // --------------------------------------------------------
    vedic_32x32_rca multiplier (
        .A(A),
        .B(B),
        .P(product)
    );

    // --------------------------------------------------------
    // Accumulator
    //
    // At every enabled clock:
    //     acc_out = acc_out + product
    //
    // Reset clears the accumulator to zero.
    // --------------------------------------------------------
    always @(posedge clk) begin

        if (reset) begin
            acc_out <= 64'b0;
        end

        else if (enable) begin
            acc_out <= acc_out + product;
        end

    end

endmodule
