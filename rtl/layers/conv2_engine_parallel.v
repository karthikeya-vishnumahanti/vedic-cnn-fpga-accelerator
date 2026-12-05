`timescale 1ns / 1ps
// ============================================================
// Conv2 engine (PARALLEL): computes all 16 filters of conv2,
// using 16 mac8_rca units running simultaneously.
//
// Different from conv1 in one key way: each conv2 filter looks
// at ALL 6 channels from conv1's pooled output (not just 1
// channel like conv1 did on the raw image), so each filter now
// has 6x5x5 = 150 weights instead of 25, and each output
// position needs 150 multiply-accumulates instead of 25.
// ============================================================

module conv2_engine_parallel (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    output reg          done,
    output reg  [5:0]   out_addr,   // output position, 0..63 (8x8)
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

    // ---------------- memories ----------------
    reg signed [7:0]  pool_mem   [0:863];     // 6 channels x 144 positions, channel-major
    reg signed [7:0]  weight_mem [0:2399];    // 16 filters x 6 x 25, filter-major
    reg signed [31:0] bias_mem   [0:15];

    initial begin
        $readmemh("pool1_channel_major.mem", pool_mem);
        $readmemh("conv2_W.mem", weight_mem);
        $readmemh("conv2_b.mem", bias_mem);
    end

    // ---------------- 16 MAC units, one per filter ----------------
    reg  signed [7:0] mac_A;
    reg  signed [7:0] mac_B [0:15];
    reg               mac_en, mac_rst;
    wire signed [31:0] mac_acc [0:15];

    genvar g;
    generate
        for (g = 0; g < 16; g = g + 1) begin : macs
            mac8_rca mac_inst (
                .clk(clk), .rst(mac_rst), .en(mac_en),
                .A(mac_A), .B(mac_B[g]), .acc(mac_acc[g])
            );
        end
    endgenerate

    // ---------------- control FSM ----------------
    localparam S_IDLE   = 0;
    localparam S_CLEAR  = 1;
    localparam S_TAP    = 2;
    localparam S_FLUSH1 = 3;
    localparam S_FLUSH2 = 4;
    localparam S_STORE  = 5;
    localparam S_NEXT   = 6;
    localparam S_DONE   = 7;

    reg [3:0] state;
    reg [5:0] pos;
    reg [7:0] tap;
    integer f;

    wire [2:0] out_i = pos / 8;
    wire [2:0] out_j = pos % 8;
    wire [2:0] ch    = tap / 25;
    wire [4:0] subtap = tap % 25;
    wire [2:0] kh = subtap / 5;
    wire [2:0] kw = subtap % 5;
    wire [9:0] pool_addr = ch*144 + (out_i + kh)*12 + (out_j + kw);

    always @(posedge clk) begin
        if (rst) begin
            state     <= S_IDLE;
            pos       <= 0;
            tap       <= 0;
            done      <= 0;
            out_valid <= 0;
            mac_en    <= 0;
            mac_rst   <= 1;
        end else begin
            out_valid <= 0;
            case (state)
                S_IDLE: begin
                    mac_rst <= 1;
                    if (start) begin
                        pos   <= 0;
                        state <= S_CLEAR;
                    end
                end

                S_CLEAR: begin
                    mac_rst <= 1;
                    tap     <= 0;
                    state   <= S_TAP;
                end

                S_TAP: begin
                    mac_rst <= 0;
                    mac_A   <= pool_mem[pool_addr];
                    for (f = 0; f < 16; f = f + 1)
                        mac_B[f] <= weight_mem[f*150 + tap];
                    mac_en <= 1;
                    if (tap == 149)
                        state <= S_FLUSH1;
                    else
                        tap <= tap + 1;
                end

                S_FLUSH1: begin
                    mac_en <= 0;
                    state  <= S_FLUSH2;
                end

                S_FLUSH2: begin
                    state <= S_STORE;
                end

                S_STORE: begin
                    out_addr <= pos;
                    out_f0  <= mac_acc[0]  + bias_mem[0];
                    out_f1  <= mac_acc[1]  + bias_mem[1];
                    out_f2  <= mac_acc[2]  + bias_mem[2];
                    out_f3  <= mac_acc[3]  + bias_mem[3];
                    out_f4  <= mac_acc[4]  + bias_mem[4];
                    out_f5  <= mac_acc[5]  + bias_mem[5];
                    out_f6  <= mac_acc[6]  + bias_mem[6];
                    out_f7  <= mac_acc[7]  + bias_mem[7];
                    out_f8  <= mac_acc[8]  + bias_mem[8];
                    out_f9  <= mac_acc[9]  + bias_mem[9];
                    out_f10 <= mac_acc[10] + bias_mem[10];
                    out_f11 <= mac_acc[11] + bias_mem[11];
                    out_f12 <= mac_acc[12] + bias_mem[12];
                    out_f13 <= mac_acc[13] + bias_mem[13];
                    out_f14 <= mac_acc[14] + bias_mem[14];
                    out_f15 <= mac_acc[15] + bias_mem[15];
                    out_valid <= 1;
                    state     <= S_NEXT;
                end

                S_NEXT: begin
                    if (pos == 63) begin
                        state <= S_DONE;
                    end else begin
                        pos   <= pos + 1;
                        state <= S_CLEAR;
                    end
                end

                S_DONE: begin
                    done <= 1;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
