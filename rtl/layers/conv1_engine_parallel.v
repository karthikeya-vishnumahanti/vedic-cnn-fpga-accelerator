`timescale 1ns / 1ps
// ============================================================
// Conv1 engine (PARALLEL): computes ALL 6 filters of conv1 at
// once, using 6 mac8_rca units running simultaneously -- one
// per filter, instead of reusing 1 MAC six times.
//
// Same pixel is fed to all 6 MACs each cycle (since all 6
// filters look at the same part of the image at the same time),
// but each MAC gets its OWN filter's trained weight.
//
// This is ~6x faster than the MVP single-MAC version, since all
// 6 filters' multiply-accumulates happen in the same clock cycle.
// ============================================================

module conv1_engine_parallel #(
    parameter PRELOAD_IMAGE = 1
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    // NEW: lets outside logic (eventually the AXI interface) write a
    // fresh image in before each run, instead of the image being
    // fixed forever. If nothing ever writes, the demo image loaded
    // by $readmemh below is still used -- so nothing existing breaks.
    input  wire        img_wr_en,
    input  wire [9:0]  img_wr_addr,
    input  wire [7:0]  img_wr_data,
    output reg         done,
    output reg  [9:0]  out_addr,          // output position, 0..575
    output reg  signed [31:0] out_f0,
    output reg  signed [31:0] out_f1,
    output reg  signed [31:0] out_f2,
    output reg  signed [31:0] out_f3,
    output reg  signed [31:0] out_f4,
    output reg  signed [31:0] out_f5,
    output reg         out_valid
);

    // ---------------- memories ----------------
    reg signed [7:0]  image_mem  [0:783];     // 28x28 quantized image
    reg signed [7:0]  weight_mem [0:149];     // 6 filters x 25 weights (filter-major)
    reg signed [31:0] bias_mem   [0:5];       // 6 filters' biases

    // Image is no longer loaded from a fixed file -- it MUST be
    // written in through img_wr_en/img_wr_addr/img_wr_data before
    // 'start' is pulsed. Weights and biases stay file-loaded since
    // those are permanent, trained values baked into the chip.
    initial begin
        if (PRELOAD_IMAGE)
            $readmemh("test_image.mem", image_mem);
        $readmemh("conv1_W.mem", weight_mem);
        $readmemh("conv1_b.mem", bias_mem);
    end

    // NEW: write a new pixel any time the AXI side asks for it.
    // This can happen even while the previous run's results are
    // still being read -- just don't write while start is running
    // a computation, or you'd be changing the picture mid-thought.
    always @(posedge clk) begin
        if (img_wr_en)
            image_mem[img_wr_addr] <= img_wr_data;
    end

    // ---------------- 6 MAC units, one per filter ----------------
    reg  signed [7:0] mac_A;              // same pixel goes to all 6
    reg  signed [7:0] mac_B [0:5];        // each filter's own weight
    reg               mac_en, mac_rst;
    wire signed [31:0] mac_acc [0:5];

    genvar g;
    generate
        for (g = 0; g < 6; g = g + 1) begin : macs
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
    reg [9:0] pos;
    reg [4:0] tap;
    integer f;

    wire [4:0] out_i = pos / 24;
    wire [4:0] out_j = pos % 24;
    wire [2:0] kh = tap / 5;
    wire [2:0] kw = tap % 5;
    wire [9:0] img_addr = (out_i + kh) * 28 + (out_j + kw);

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
                    mac_A   <= image_mem[img_addr];
                    for (f = 0; f < 6; f = f + 1)
                        mac_B[f] <= weight_mem[f*25 + tap];
                    mac_en <= 1;
                    if (tap == 24)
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
                    out_addr  <= pos;
                    out_f0    <= mac_acc[0] + bias_mem[0];
                    out_f1    <= mac_acc[1] + bias_mem[1];
                    out_f2    <= mac_acc[2] + bias_mem[2];
                    out_f3    <= mac_acc[3] + bias_mem[3];
                    out_f4    <= mac_acc[4] + bias_mem[4];
                    out_f5    <= mac_acc[5] + bias_mem[5];
                    out_valid <= 1;
                    state     <= S_NEXT;
                end

                S_NEXT: begin
                    if (pos == 575) begin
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
