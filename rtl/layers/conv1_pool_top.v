`timescale 1ns / 1ps
// ============================================================
// Conv1 + ReLU + 2x2 Max-Pool engine.
//
// Runs your existing conv1_engine_parallel, then as each of its
// 576 outputs arrives: applies ReLU (negative numbers become 0
// -- this is standard for CNNs, it just means "ignore negative
// activations"), and buffers the result.
//
// Once conv1 finishes, a second stage slides a 2x2 window over
// the buffered 24x24x6 data and keeps only the LARGEST value in
// each block -- shrinking 24x24x6 down to 12x12x6. This is what
// "max pooling" means: keep the strongest signal, throw the
// rest away, which both shrinks the data and makes the network
// less sensitive to exactly where a feature appears.
// ============================================================

module conv1_pool_top (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire        img_wr_en,      // NEW: pass-through to conv1
    input  wire [9:0]  img_wr_addr,
    input  wire [7:0]  img_wr_data,
    output reg          done,
    output reg  [7:0]   out_addr,   // pooled output position, 0..143
    output reg  signed [31:0] out_f0,
    output reg  signed [31:0] out_f1,
    output reg  signed [31:0] out_f2,
    output reg  signed [31:0] out_f3,
    output reg  signed [31:0] out_f4,
    output reg  signed [31:0] out_f5,
    output reg          out_valid
);

    // ---------------- run conv1 underneath ----------------
    wire        c1_done, c1_valid;
    wire [9:0]  c1_addr;
    wire signed [31:0] c1_f0, c1_f1, c1_f2, c1_f3, c1_f4, c1_f5;

    conv1_engine_parallel conv1 (
        .clk(clk), .rst(rst), .start(start), .done(c1_done),
        .img_wr_en(img_wr_en), .img_wr_addr(img_wr_addr), .img_wr_data(img_wr_data),
        .out_addr(c1_addr),
        .out_f0(c1_f0), .out_f1(c1_f1), .out_f2(c1_f2),
        .out_f3(c1_f3), .out_f4(c1_f4), .out_f5(c1_f5),
        .out_valid(c1_valid)
    );

    // ---------------- ReLU + buffer (6 filters x 576 positions) ----------------
    reg signed [31:0] buf_f0 [0:575];
    reg signed [31:0] buf_f1 [0:575];
    reg signed [31:0] buf_f2 [0:575];
    reg signed [31:0] buf_f3 [0:575];
    reg signed [31:0] buf_f4 [0:575];
    reg signed [31:0] buf_f5 [0:575];

    function signed [31:0] relu;
        input signed [31:0] x;
        relu = (x[31] == 1'b0) ? x : 32'sd0;  // negative (sign bit set) -> 0
    endfunction

    always @(posedge clk) begin
        if (c1_valid) begin
            buf_f0[c1_addr] <= relu(c1_f0);
            buf_f1[c1_addr] <= relu(c1_f1);
            buf_f2[c1_addr] <= relu(c1_f2);
            buf_f3[c1_addr] <= relu(c1_f3);
            buf_f4[c1_addr] <= relu(c1_f4);
            buf_f5[c1_addr] <= relu(c1_f5);
        end
    end

    // ---------------- pooling FSM ----------------
    localparam P_WAIT  = 0;
    localparam P_READ  = 1;
    localparam P_STORE = 2;
    localparam P_NEXT  = 3;
    localparam P_DONE  = 4;

    reg [2:0] pstate;
    reg [7:0] ppos;       // 0..143

    wire [3:0] pi = ppos / 12;
    wire [3:0] pj = ppos % 12;
    wire [4:0] i0 = pi * 2;
    wire [4:0] j0 = pj * 2;
    wire [9:0] a00 = i0*24 + j0;
    wire [9:0] a01 = i0*24 + j0 + 1;
    wire [9:0] a10 = (i0+1)*24 + j0;
    wire [9:0] a11 = (i0+1)*24 + j0 + 1;

    function signed [31:0] max4;
        input signed [31:0] v0, v1, v2, v3;
        reg signed [31:0] m01, m23;
        begin
            m01 = (v0 > v1) ? v0 : v1;
            m23 = (v2 > v3) ? v2 : v3;
            max4 = (m01 > m23) ? m01 : m23;
        end
    endfunction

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
                    if (c1_done) begin
                        ppos   <= 0;
                        pstate <= P_READ;
                    end
                end

                P_READ: begin
                    // one cycle to let the memory reads settle
                    pstate <= P_STORE;
                end

                P_STORE: begin
                    out_addr  <= ppos;
                    out_f0    <= max4(buf_f0[a00], buf_f0[a01], buf_f0[a10], buf_f0[a11]);
                    out_f1    <= max4(buf_f1[a00], buf_f1[a01], buf_f1[a10], buf_f1[a11]);
                    out_f2    <= max4(buf_f2[a00], buf_f2[a01], buf_f2[a10], buf_f2[a11]);
                    out_f3    <= max4(buf_f3[a00], buf_f3[a01], buf_f3[a10], buf_f3[a11]);
                    out_f4    <= max4(buf_f4[a00], buf_f4[a01], buf_f4[a10], buf_f4[a11]);
                    out_f5    <= max4(buf_f5[a00], buf_f5[a01], buf_f5[a10], buf_f5[a11]);
                    out_valid <= 1;
                    pstate    <= P_NEXT;
                end

                P_NEXT: begin
                    if (ppos == 143) begin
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
