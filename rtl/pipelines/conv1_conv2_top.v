`timescale 1ns / 1ps
// ============================================================
// Conv1 -> Pool -> Rescale -> Conv2, all connected as ONE piece.
//
// This is the first real "no file copying between stages"
// milestone: conv1_pool_top's output feeds DIRECTLY into 6
// rescale_relu circuits, whose outputs get buffered and fed
// straight into conv2's computation -- all automatic, on-chip.
// ============================================================

module conv1_conv2_top (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    output reg          done,
    output reg  [5:0]   out_addr,   // conv2 output position, 0..63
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

    // ---------------- stage 1: conv1 + pool (unchanged, already proven) ---
    wire        c1_done, c1_valid;
    wire [7:0]  c1_addr;
    wire signed [31:0] c1_f0, c1_f1, c1_f2, c1_f3, c1_f4, c1_f5;

    conv1_pool_top conv1 (
        .clk(clk), .rst(rst), .start(start), .done(c1_done),
        .img_wr_en(1'b0), .img_wr_addr(10'd0), .img_wr_data(8'd0),
        .out_addr(c1_addr),
        .out_f0(c1_f0), .out_f1(c1_f1), .out_f2(c1_f2),
        .out_f3(c1_f3), .out_f4(c1_f4), .out_f5(c1_f5),
        .out_valid(c1_valid)
    );

    // ---------------- stage 2: rescale each of the 6 channels ----------
    wire [7:0] rq0, rq1, rq2, rq3, rq4, rq5;
    rescale_relu #(.SCALE_Q16(358)) rs0 (.raw_in(c1_f0), .q_out(rq0));
    rescale_relu #(.SCALE_Q16(358)) rs1 (.raw_in(c1_f1), .q_out(rq1));
    rescale_relu #(.SCALE_Q16(358)) rs2 (.raw_in(c1_f2), .q_out(rq2));
    rescale_relu #(.SCALE_Q16(358)) rs3 (.raw_in(c1_f3), .q_out(rq3));
    rescale_relu #(.SCALE_Q16(358)) rs4 (.raw_in(c1_f4), .q_out(rq4));
    rescale_relu #(.SCALE_Q16(358)) rs5 (.raw_in(c1_f5), .q_out(rq5));

    // ---------------- buffer: 6 channels x 144 positions, channel-major -
    // (same layout conv2 has always expected -- this REPLACES the old
    // pool1_channel_major.mem file, now filled automatically on-chip)
    reg signed [7:0] pool_buf [0:863];

    always @(posedge clk) begin
        if (c1_valid) begin
            pool_buf[0*144 + c1_addr] <= rq0;
            pool_buf[1*144 + c1_addr] <= rq1;
            pool_buf[2*144 + c1_addr] <= rq2;
            pool_buf[3*144 + c1_addr] <= rq3;
            pool_buf[4*144 + c1_addr] <= rq4;
            pool_buf[5*144 + c1_addr] <= rq5;
        end
    end

    // ---------------- stage 3: conv2 (same math as conv2_engine_parallel,
    // but reading the LIVE buffer above instead of a $readmemh file) -----
    reg signed [7:0]  weight_mem [0:2399];   // still loaded from real trained weights
    reg signed [31:0] bias_mem   [0:15];
    initial begin
        $readmemh("conv2_W.mem", weight_mem);
        $readmemh("conv2_b.mem", bias_mem);
    end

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

    localparam S_WAIT_C1 = 0;
    localparam S_CLEAR   = 1;
    localparam S_TAP     = 2;
    localparam S_FLUSH1  = 3;
    localparam S_FLUSH2  = 4;
    localparam S_STORE   = 5;
    localparam S_NEXT    = 6;
    localparam S_DONE    = 7;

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
            state     <= S_WAIT_C1;
            pos       <= 0;
            tap       <= 0;
            done      <= 0;
            out_valid <= 0;
            mac_en    <= 0;
            mac_rst   <= 1;
        end else begin
            out_valid <= 0;
            case (state)
                S_WAIT_C1: begin
                    mac_rst <= 1;
                    // wait for conv1 to fully finish filling pool_buf
                    if (c1_done) begin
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
                    mac_A   <= pool_buf[pool_addr];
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

                default: state <= S_WAIT_C1;
            endcase
        end
    end

endmodule
