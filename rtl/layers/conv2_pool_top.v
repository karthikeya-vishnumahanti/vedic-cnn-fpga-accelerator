`timescale 1ns / 1ps
// ============================================================
// Conv2 + ReLU + 2x2 Max-Pool engine.
//
// Same idea as conv1_pool_top, but for conv2's 16 filters:
// buffers conv2's 8x8x16 output, applies ReLU, then 2x2 max
// pools it down to 4x4x16.
// ============================================================

module conv2_pool_top (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    output reg          done,
    output reg  [3:0]   out_addr,   // pooled output position, 0..15 (4x4)
    output reg  signed [31:0] out_f0,  output reg signed [31:0] out_f1,
    output reg  signed [31:0] out_f2,  output reg signed [31:0] out_f3,
    output reg  signed [31:0] out_f4,  output reg signed [31:0] out_f5,
    output reg  signed [31:0] out_f6,  output reg signed [31:0] out_f7,
    output reg  signed [31:0] out_f8,  output reg signed [31:0] out_f9,
    output reg  signed [31:0] out_f10, output reg signed [31:0] out_f11,
    output reg  signed [31:0] out_f12, output reg signed [31:0] out_f13,
    output reg  signed [31:0] out_f14, output reg signed [31:0] out_f15,
    output reg          out_valid
);

    // ---------------- run conv2 underneath ----------------
    wire        c2_done, c2_valid;
    wire [5:0]  c2_addr;
    wire signed [31:0] c2_f0, c2_f1, c2_f2, c2_f3, c2_f4, c2_f5, c2_f6, c2_f7;
    wire signed [31:0] c2_f8, c2_f9, c2_f10, c2_f11, c2_f12, c2_f13, c2_f14, c2_f15;

    conv2_engine_parallel conv2 (
        .clk(clk), .rst(rst), .start(start), .done(c2_done),
        .out_addr(c2_addr),
        .out_f0(c2_f0), .out_f1(c2_f1), .out_f2(c2_f2), .out_f3(c2_f3),
        .out_f4(c2_f4), .out_f5(c2_f5), .out_f6(c2_f6), .out_f7(c2_f7),
        .out_f8(c2_f8), .out_f9(c2_f9), .out_f10(c2_f10), .out_f11(c2_f11),
        .out_f12(c2_f12), .out_f13(c2_f13), .out_f14(c2_f14), .out_f15(c2_f15),
        .out_valid(c2_valid)
    );

    // ---------------- ReLU + buffer (16 filters x 64 positions) ----------------
    reg signed [31:0] buf_f [0:15][0:63];

    function signed [31:0] relu;
        input signed [31:0] x;
        relu = (x[31] == 1'b0) ? x : 32'sd0;
    endfunction

    always @(posedge clk) begin
        if (c2_valid) begin
            buf_f[0][c2_addr]  <= relu(c2_f0);  buf_f[1][c2_addr]  <= relu(c2_f1);
            buf_f[2][c2_addr]  <= relu(c2_f2);  buf_f[3][c2_addr]  <= relu(c2_f3);
            buf_f[4][c2_addr]  <= relu(c2_f4);  buf_f[5][c2_addr]  <= relu(c2_f5);
            buf_f[6][c2_addr]  <= relu(c2_f6);  buf_f[7][c2_addr]  <= relu(c2_f7);
            buf_f[8][c2_addr]  <= relu(c2_f8);  buf_f[9][c2_addr]  <= relu(c2_f9);
            buf_f[10][c2_addr] <= relu(c2_f10); buf_f[11][c2_addr] <= relu(c2_f11);
            buf_f[12][c2_addr] <= relu(c2_f12); buf_f[13][c2_addr] <= relu(c2_f13);
            buf_f[14][c2_addr] <= relu(c2_f14); buf_f[15][c2_addr] <= relu(c2_f15);
        end
    end

    // ---------------- pooling FSM ----------------
    localparam P_WAIT  = 0;
    localparam P_READ  = 1;
    localparam P_STORE = 2;
    localparam P_NEXT  = 3;
    localparam P_DONE  = 4;

    reg [2:0] pstate;
    reg [3:0] ppos;      // 0..15

    wire [1:0] pi = ppos / 4;
    wire [1:0] pj = ppos % 4;
    wire [2:0] i0 = pi * 2;
    wire [2:0] j0 = pj * 2;
    wire [5:0] a00 = i0*8 + j0;
    wire [5:0] a01 = i0*8 + j0 + 1;
    wire [5:0] a10 = (i0+1)*8 + j0;
    wire [5:0] a11 = (i0+1)*8 + j0 + 1;

    function signed [31:0] max4;
        input signed [31:0] v0, v1, v2, v3;
        reg signed [31:0] m01, m23;
        begin
            m01 = (v0 > v1) ? v0 : v1;
            m23 = (v2 > v3) ? v2 : v3;
            max4 = (m01 > m23) ? m01 : m23;
        end
    endfunction

    integer k;

    always @(posedge clk) begin
        if (rst) begin
            pstate    <= P_WAIT;
            ppos      <= 0;
            done      <= 0;
            out_valid <= 0;
        end else begin
            out_valid <= 0;
            case (pstate)
                P_WAIT: begin
                    if (c2_done) begin
                        ppos   <= 0;
                        pstate <= P_READ;
                    end
                end

                P_READ: begin
                    pstate <= P_STORE;
                end

                P_STORE: begin
                    out_addr <= ppos;
                    out_f0  <= max4(buf_f[0][a00],  buf_f[0][a01],  buf_f[0][a10],  buf_f[0][a11]);
                    out_f1  <= max4(buf_f[1][a00],  buf_f[1][a01],  buf_f[1][a10],  buf_f[1][a11]);
                    out_f2  <= max4(buf_f[2][a00],  buf_f[2][a01],  buf_f[2][a10],  buf_f[2][a11]);
                    out_f3  <= max4(buf_f[3][a00],  buf_f[3][a01],  buf_f[3][a10],  buf_f[3][a11]);
                    out_f4  <= max4(buf_f[4][a00],  buf_f[4][a01],  buf_f[4][a10],  buf_f[4][a11]);
                    out_f5  <= max4(buf_f[5][a00],  buf_f[5][a01],  buf_f[5][a10],  buf_f[5][a11]);
                    out_f6  <= max4(buf_f[6][a00],  buf_f[6][a01],  buf_f[6][a10],  buf_f[6][a11]);
                    out_f7  <= max4(buf_f[7][a00],  buf_f[7][a01],  buf_f[7][a10],  buf_f[7][a11]);
                    out_f8  <= max4(buf_f[8][a00],  buf_f[8][a01],  buf_f[8][a10],  buf_f[8][a11]);
                    out_f9  <= max4(buf_f[9][a00],  buf_f[9][a01],  buf_f[9][a10],  buf_f[9][a11]);
                    out_f10 <= max4(buf_f[10][a00], buf_f[10][a01], buf_f[10][a10], buf_f[10][a11]);
                    out_f11 <= max4(buf_f[11][a00], buf_f[11][a01], buf_f[11][a10], buf_f[11][a11]);
                    out_f12 <= max4(buf_f[12][a00], buf_f[12][a01], buf_f[12][a10], buf_f[12][a11]);
                    out_f13 <= max4(buf_f[13][a00], buf_f[13][a01], buf_f[13][a10], buf_f[13][a11]);
                    out_f14 <= max4(buf_f[14][a00], buf_f[14][a01], buf_f[14][a10], buf_f[14][a11]);
                    out_f15 <= max4(buf_f[15][a00], buf_f[15][a01], buf_f[15][a10], buf_f[15][a11]);
                    out_valid <= 1;
                    pstate    <= P_NEXT;
                end

                P_NEXT: begin
                    if (ppos == 15) begin
                        pstate <= P_DONE;
                    end else begin
                        ppos   <= ppos + 1;
                        pstate <= P_READ;
                    end
                end

                P_DONE: begin
                    done <= 1;
                end

                default: pstate <= P_WAIT;
            endcase
        end
    end

endmodule
