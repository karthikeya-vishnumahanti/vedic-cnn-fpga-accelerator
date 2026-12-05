`timescale 1ns / 1ps
// ============================================================
// Conv1 -> Pool -> Rescale -> Conv2 -> Pool -> Rescale -> FC1
// All connected as ONE continuous circuit.
// ============================================================

module conv1_to_fc1_top (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire        img_wr_en,      // NEW: pass-through to conv1
    input  wire [9:0]  img_wr_addr,
    input  wire [7:0]  img_wr_data,
    output reg          done,
    output reg  [6:0]   out_addr,   // FC1 output, 0..119
    output reg  signed [31:0] out_data,
    output reg          out_valid
);

    // ============ stage 1: conv1 + pool (unchanged) ============
    wire        c1_done, c1_valid;
    wire [7:0]  c1_addr;
    wire signed [31:0] c1_f0, c1_f1, c1_f2, c1_f3, c1_f4, c1_f5;

    conv1_pool_top conv1 (
        .clk(clk), .rst(rst), .start(start), .done(c1_done),
        .img_wr_en(img_wr_en), .img_wr_addr(img_wr_addr), .img_wr_data(img_wr_data),
        .out_addr(c1_addr),
        .out_f0(c1_f0), .out_f1(c1_f1), .out_f2(c1_f2),
        .out_f3(c1_f3), .out_f4(c1_f4), .out_f5(c1_f5),
        .out_valid(c1_valid)
    );

    // ============ stage 2: rescale conv1's 6 channels ============
    wire [7:0] rq0, rq1, rq2, rq3, rq4, rq5;
    rescale_relu #(.SCALE_Q16(358)) rs0 (.raw_in(c1_f0), .q_out(rq0));
    rescale_relu #(.SCALE_Q16(358)) rs1 (.raw_in(c1_f1), .q_out(rq1));
    rescale_relu #(.SCALE_Q16(358)) rs2 (.raw_in(c1_f2), .q_out(rq2));
    rescale_relu #(.SCALE_Q16(358)) rs3 (.raw_in(c1_f3), .q_out(rq3));
    rescale_relu #(.SCALE_Q16(358)) rs4 (.raw_in(c1_f4), .q_out(rq4));
    rescale_relu #(.SCALE_Q16(358)) rs5 (.raw_in(c1_f5), .q_out(rq5));

    reg signed [7:0] pool1_buf [0:863];
    always @(posedge clk) begin
        if (c1_valid) begin
            pool1_buf[0*144 + c1_addr] <= rq0;
            pool1_buf[1*144 + c1_addr] <= rq1;
            pool1_buf[2*144 + c1_addr] <= rq2;
            pool1_buf[3*144 + c1_addr] <= rq3;
            pool1_buf[4*144 + c1_addr] <= rq4;
            pool1_buf[5*144 + c1_addr] <= rq5;
        end
    end

    // ============ stage 3: conv2 (16 MACs, reading pool1_buf) ============
    reg signed [7:0]  c2_weight_mem [0:2399];
    reg signed [31:0] c2_bias_mem   [0:15];
    initial begin
        $readmemh("conv2_W.mem", c2_weight_mem);
        $readmemh("conv2_b.mem", c2_bias_mem);
    end

    reg  signed [7:0] c2_mac_A;
    reg  signed [7:0] c2_mac_B [0:15];
    reg               c2_mac_en, c2_mac_rst;
    wire signed [31:0] c2_mac_acc [0:15];

    genvar g2;
    generate
        for (g2 = 0; g2 < 16; g2 = g2 + 1) begin : c2macs
            mac8_rca mac_inst (
                .clk(clk), .rst(c2_mac_rst), .en(c2_mac_en),
                .A(c2_mac_A), .B(c2_mac_B[g2]), .acc(c2_mac_acc[g2])
            );
        end
    endgenerate

    localparam C2_WAIT=0, C2_CLEAR=1, C2_TAP=2, C2_FLUSH1=3, C2_FLUSH2=4, C2_STORE=5, C2_NEXT=6, C2_DONE=7;
    reg [3:0] c2_state;
    reg [5:0] c2_pos;
    reg [7:0] c2_tap;
    integer f2;

    wire [2:0] c2_out_i = c2_pos / 8;
    wire [2:0] c2_out_j = c2_pos % 8;
    wire [2:0] c2_ch    = c2_tap / 25;
    wire [4:0] c2_subtap = c2_tap % 25;
    wire [2:0] c2_kh = c2_subtap / 5;
    wire [2:0] c2_kw = c2_subtap % 5;
    wire [9:0] c2_pool_addr = c2_ch*144 + (c2_out_i + c2_kh)*12 + (c2_out_j + c2_kw);

    reg signed [31:0] c2_out_f [0:15];
    reg c2_done, c2_valid;
    reg [5:0] c2_out_addr;

    always @(posedge clk) begin
        if (rst) begin
            c2_state <= C2_WAIT; c2_pos <= 0; c2_tap <= 0;
            c2_done <= 0; c2_valid <= 0; c2_mac_en <= 0; c2_mac_rst <= 1;
        end else begin
            c2_valid <= 0;
            case (c2_state)
                C2_WAIT: begin
                    c2_mac_rst <= 1;
                    if (c1_done) begin c2_pos <= 0; c2_state <= C2_CLEAR; end
                end
                C2_CLEAR: begin c2_mac_rst <= 1; c2_tap <= 0; c2_state <= C2_TAP; end
                C2_TAP: begin
                    c2_mac_rst <= 0;
                    c2_mac_A <= pool1_buf[c2_pool_addr];
                    for (f2 = 0; f2 < 16; f2 = f2 + 1)
                        c2_mac_B[f2] <= c2_weight_mem[f2*150 + c2_tap];
                    c2_mac_en <= 1;
                    if (c2_tap == 149) c2_state <= C2_FLUSH1;
                    else c2_tap <= c2_tap + 1;
                end
                C2_FLUSH1: begin c2_mac_en <= 0; c2_state <= C2_FLUSH2; end
                C2_FLUSH2: begin c2_state <= C2_STORE; end
                C2_STORE: begin
                    c2_out_addr <= c2_pos;
                    for (f2 = 0; f2 < 16; f2 = f2 + 1)
                        c2_out_f[f2] <= c2_mac_acc[f2] + c2_bias_mem[f2];
                    c2_valid <= 1;
                    c2_state <= C2_NEXT;
                end
                C2_NEXT: begin
                    if (c2_pos == 63) c2_state <= C2_DONE;
                    else begin c2_pos <= c2_pos + 1; c2_state <= C2_CLEAR; end
                end
                C2_DONE: c2_done <= 1;
                default: c2_state <= C2_WAIT;
            endcase
        end
    end

    // ============ stage 4: ReLU-buffer conv2's 16 channels ============
    reg signed [31:0] c2_buf [0:15][0:63];
    integer k4;
    always @(posedge clk) begin
        if (c2_valid) begin
            for (k4 = 0; k4 < 16; k4 = k4 + 1)
                c2_buf[k4][c2_out_addr] <= (c2_out_f[k4][31]) ? 32'sd0 : c2_out_f[k4];
        end
    end

    // ============ stage 5: pool2 (2x2 max) + rescale (Q16=233) ============
    localparam P2_WAIT=0, P2_READ=1, P2_STORE=2, P2_NEXT=3, P2_DONE=4;
    reg [2:0] p2_state;
    reg [3:0] p2_pos;  // 0..15

    wire [1:0] p2_pi = p2_pos / 4;
    wire [1:0] p2_pj = p2_pos % 4;
    wire [2:0] p2_i0 = p2_pi * 2;
    wire [2:0] p2_j0 = p2_pj * 2;
    wire [5:0] p2_a00 = p2_i0*8 + p2_j0;
    wire [5:0] p2_a01 = p2_i0*8 + p2_j0 + 1;
    wire [5:0] p2_a10 = (p2_i0+1)*8 + p2_j0;
    wire [5:0] p2_a11 = (p2_i0+1)*8 + p2_j0 + 1;

    function signed [31:0] max4;
        input signed [31:0] v0, v1, v2, v3;
        reg signed [31:0] m01, m23;
        begin
            m01 = (v0 > v1) ? v0 : v1;
            m23 = (v2 > v3) ? v2 : v3;
            max4 = (m01 > m23) ? m01 : m23;
        end
    endfunction

    reg signed [31:0] p2_max [0:15];
    reg p2_done, p2_valid;
    reg [3:0] p2_out_addr;
    integer k5;

    always @(posedge clk) begin
        if (rst) begin
            p2_state <= P2_WAIT; p2_pos <= 0; p2_done <= 0; p2_valid <= 0;
        end else begin
            p2_valid <= 0;
            case (p2_state)
                P2_WAIT: if (c2_done) begin p2_pos <= 0; p2_state <= P2_READ; end
                P2_READ: p2_state <= P2_STORE;
                P2_STORE: begin
                    p2_out_addr <= p2_pos;
                    for (k5 = 0; k5 < 16; k5 = k5 + 1)
                        p2_max[k5] <= max4(c2_buf[k5][p2_a00], c2_buf[k5][p2_a01],
                                            c2_buf[k5][p2_a10], c2_buf[k5][p2_a11]);
                    p2_valid <= 1;
                    p2_state <= P2_NEXT;
                end
                P2_NEXT: begin
                    if (p2_pos == 15) p2_state <= P2_DONE;
                    else begin p2_pos <= p2_pos + 1; p2_state <= P2_READ; end
                end
                P2_DONE: p2_done <= 1;
                default: p2_state <= P2_WAIT;
            endcase
        end
    end

    // rescale each of the 16 pooled channels (Q16 = 233, conv2's own weight scale)
    wire [7:0] p2_rq [0:15];
    genvar g3;
    generate
        for (g3 = 0; g3 < 16; g3 = g3 + 1) begin : p2resc
            rescale_relu #(.SCALE_Q16(233)) rs (.raw_in(p2_max[g3]), .q_out(p2_rq[g3]));
        end
    endgenerate

    // flatten into the 256-entry FC1 input buffer, channel-major: idx = c*16+pos
    reg signed [7:0] fc_in_buf [0:255];
    integer k6;
    always @(posedge clk) begin
        if (p2_valid) begin
            for (k6 = 0; k6 < 16; k6 = k6 + 1)
                fc_in_buf[k6*16 + p2_out_addr] <= p2_rq[k6];
        end
    end

    // ============ stage 6: FC1 (single MAC, 256x120 taps) ============
    reg signed [7:0]  fc1_weight_mem [0:30719];
    reg signed [31:0] fc1_bias_mem   [0:119];
    initial begin
        $readmemh("fc1_W.mem", fc1_weight_mem);
        $readmemh("fc1_b.mem", fc1_bias_mem);
    end

    reg  signed [7:0] fc_mac_A, fc_mac_B;
    reg               fc_mac_en, fc_mac_rst;
    wire signed [31:0] fc_mac_acc;

    mac8_rca fc1_mac (
        .clk(clk), .rst(fc_mac_rst), .en(fc_mac_en),
        .A(fc_mac_A), .B(fc_mac_B), .acc(fc_mac_acc)
    );

    localparam F_WAIT=0, F_CLEAR=1, F_TAP=2, F_FLUSH1=3, F_FLUSH2=4, F_STORE=5, F_NEXT=6, F_DONE=7;
    reg [3:0] f_state;
    reg [6:0] f_out_i;   // 0..119
    reg [8:0] f_in_i;    // 0..255

    always @(posedge clk) begin
        if (rst) begin
            f_state <= F_WAIT; f_out_i <= 0; f_in_i <= 0;
            done <= 0; out_valid <= 0; fc_mac_en <= 0; fc_mac_rst <= 1;
        end else begin
            out_valid <= 0;
            case (f_state)
                F_WAIT: begin
                    fc_mac_rst <= 1;
                    if (p2_done) begin f_out_i <= 0; f_state <= F_CLEAR; end
                end
                F_CLEAR: begin fc_mac_rst <= 1; f_in_i <= 0; f_state <= F_TAP; end
                F_TAP: begin
                    fc_mac_rst <= 0;
                    fc_mac_A <= fc_in_buf[f_in_i];
                    fc_mac_B <= fc1_weight_mem[f_in_i*120 + f_out_i];
                    fc_mac_en <= 1;
                    if (f_in_i == 255) f_state <= F_FLUSH1;
                    else f_in_i <= f_in_i + 1;
                end
                F_FLUSH1: begin fc_mac_en <= 0; f_state <= F_FLUSH2; end
                F_FLUSH2: f_state <= F_STORE;
                F_STORE: begin
                    out_addr <= f_out_i;
                    out_data <= fc_mac_acc + fc1_bias_mem[f_out_i];
                    out_valid <= 1;
                    f_state <= F_NEXT;
                end
                F_NEXT: begin
                    if (f_out_i == 119) f_state <= F_DONE;
                    else begin f_out_i <= f_out_i + 1; f_state <= F_CLEAR; end
                end
                F_DONE: done <= 1;
                default: f_state <= F_WAIT;
            endcase
        end
    end

endmodule
