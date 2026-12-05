`timescale 1ns / 1ps
// ============================================================
// THE COMPLETE PIPELINE: image in -> predicted digit out.
// conv1 -> pool -> rescale -> conv2 -> pool -> rescale ->
// FC1 -> rescale -> FC2 -> rescale -> FC3 -> argmax
// One continuous circuit, no manual steps between stages.
// ============================================================

module cnn_top (
    input  wire clk,
    input  wire rst,
    input  wire start,
    // NEW: write a fresh 28x28 image before pressing start.
    // 784 pixels total, addresses 0..783, one byte (0-127) each.
    input  wire        img_wr_en,
    input  wire [9:0]  img_wr_addr,
    input  wire [7:0]  img_wr_data,
    output reg  digit_valid,
    output reg  [3:0] digit
);

    // ===== conv1 -> FC1 (everything already built and proven) =====
    wire        p_done, p_valid;
    wire [6:0]  p_addr;
    wire signed [31:0] p_data;

    conv1_to_fc1_top pipe (
        .clk(clk), .rst(rst), .start(start), .done(p_done),
        .img_wr_en(img_wr_en), .img_wr_addr(img_wr_addr), .img_wr_data(img_wr_data),
        .out_addr(p_addr), .out_data(p_data), .out_valid(p_valid)
    );

    // rescale FC1's 120 outputs (Q16 = 205, fc1_W's own scale)
    wire [7:0] fc1_rq;
    rescale_relu #(.SCALE_Q16(205)) fc1_rs (.raw_in(p_data), .q_out(fc1_rq));

    reg signed [7:0] fc1_buf [0:119];
    always @(posedge clk) begin
        if (p_valid) fc1_buf[p_addr] <= fc1_rq;
    end

    // ===== FC2: 120 -> 84 (single MAC, sequential) =====
    reg signed [7:0]  fc2_weight_mem [0:10079];
    reg signed [31:0] fc2_bias_mem   [0:83];
    initial begin
        $readmemh("fc2_W.mem", fc2_weight_mem);
        $readmemh("fc2_b.mem", fc2_bias_mem);
    end

    reg  signed [7:0] fc2_mac_A, fc2_mac_B;
    reg               fc2_mac_en, fc2_mac_rst;
    wire signed [31:0] fc2_mac_acc;
    mac8_rca fc2_mac (.clk(clk), .rst(fc2_mac_rst), .en(fc2_mac_en),
                       .A(fc2_mac_A), .B(fc2_mac_B), .acc(fc2_mac_acc));

    localparam W=0, CLR=1, TAP=2, FL1=3, FL2=4, STR=5, NXT=6, DN=7;
    reg [3:0] fc2_state;
    reg [6:0] fc2_out_i;   // 0..83
    reg [6:0] fc2_in_i;    // 0..119
    reg fc2_done, fc2_valid;
    reg [6:0] fc2_addr;
    reg signed [31:0] fc2_data;

    always @(posedge clk) begin
        if (rst) begin
            fc2_state<=W; fc2_out_i<=0; fc2_in_i<=0; fc2_done<=0; fc2_valid<=0;
            fc2_mac_en<=0; fc2_mac_rst<=1;
        end else begin
            fc2_valid <= 0;
            case (fc2_state)
                W: begin fc2_mac_rst<=1; if (p_done) begin fc2_out_i<=0; fc2_state<=CLR; end end
                CLR: begin fc2_mac_rst<=1; fc2_in_i<=0; fc2_state<=TAP; end
                TAP: begin
                    fc2_mac_rst<=0;
                    fc2_mac_A<=fc1_buf[fc2_in_i];
                    fc2_mac_B<=fc2_weight_mem[fc2_in_i*84+fc2_out_i];
                    fc2_mac_en<=1;
                    if (fc2_in_i==119) fc2_state<=FL1; else fc2_in_i<=fc2_in_i+1;
                end
                FL1: begin fc2_mac_en<=0; fc2_state<=FL2; end
                FL2: fc2_state<=STR;
                STR: begin
                    fc2_addr<=fc2_out_i;
                    fc2_data<=fc2_mac_acc+fc2_bias_mem[fc2_out_i];
                    fc2_valid<=1; fc2_state<=NXT;
                end
                NXT: begin
                    if (fc2_out_i==83) fc2_state<=DN;
                    else begin fc2_out_i<=fc2_out_i+1; fc2_state<=CLR; end
                end
                DN: fc2_done<=1;
                default: fc2_state<=W;
            endcase
        end
    end

    // rescale FC2's 84 outputs (Q16 = 315, fc2_W's own scale)
    wire [7:0] fc2_rq;
    rescale_relu #(.SCALE_Q16(315)) fc2_rs (.raw_in(fc2_data), .q_out(fc2_rq));

    reg signed [7:0] fc2_buf [0:83];
    always @(posedge clk) begin
        if (fc2_valid) fc2_buf[fc2_addr] <= fc2_rq;
    end

    // ===== FC3: 84 -> 10 (final logits, no rescale after) =====
    reg signed [7:0]  fc3_weight_mem [0:839];
    reg signed [31:0] fc3_bias_mem   [0:9];
    initial begin
        $readmemh("fc3_W.mem", fc3_weight_mem);
        $readmemh("fc3_b.mem", fc3_bias_mem);
    end

    reg  signed [7:0] fc3_mac_A, fc3_mac_B;
    reg               fc3_mac_en, fc3_mac_rst;
    wire signed [31:0] fc3_mac_acc;
    mac8_rca fc3_mac (.clk(clk), .rst(fc3_mac_rst), .en(fc3_mac_en),
                       .A(fc3_mac_A), .B(fc3_mac_B), .acc(fc3_mac_acc));

    reg [3:0] fc3_state;
    reg [3:0] fc3_out_i;   // 0..9
    reg [6:0] fc3_in_i;    // 0..83
    reg fc3_done;

    // ===== argmax logic (built into this same FSM) =====
    reg signed [31:0] best_val;
    reg have_any;

    always @(posedge clk) begin
        if (rst) begin
            fc3_state<=W; fc3_out_i<=0; fc3_in_i<=0; fc3_done<=0;
            fc3_mac_en<=0; fc3_mac_rst<=1;
            digit_valid<=0; digit<=0; have_any<=0; best_val<=0;
        end else begin
            digit_valid <= 0;
            case (fc3_state)
                W: begin fc3_mac_rst<=1; if (fc2_done) begin fc3_out_i<=0; fc3_state<=CLR; end end
                CLR: begin fc3_mac_rst<=1; fc3_in_i<=0; fc3_state<=TAP; end
                TAP: begin
                    fc3_mac_rst<=0;
                    fc3_mac_A<=fc2_buf[fc3_in_i];
                    fc3_mac_B<=fc3_weight_mem[fc3_in_i*10+fc3_out_i];
                    fc3_mac_en<=1;
                    if (fc3_in_i==83) fc3_state<=FL1; else fc3_in_i<=fc3_in_i+1;
                end
                FL1: begin fc3_mac_en<=0; fc3_state<=FL2; end
                FL2: fc3_state<=STR;
                STR: begin
                    // this logit is ready: fc3_mac_acc + bias -- feed straight into argmax
                    if (!have_any || (fc3_mac_acc + fc3_bias_mem[fc3_out_i]) > best_val) begin
                        best_val <= fc3_mac_acc + fc3_bias_mem[fc3_out_i];
                        digit    <= fc3_out_i;
                    end
                    have_any <= 1;
                    fc3_state <= NXT;
                end
                NXT: begin
                    if (fc3_out_i==9) fc3_state<=DN;
                    else begin fc3_out_i<=fc3_out_i+1; fc3_state<=CLR; end
                end
                DN: begin fc3_done<=1; digit_valid<=1; end
                default: fc3_state<=W;
            endcase
        end
    end

endmodule
