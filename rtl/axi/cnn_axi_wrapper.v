`timescale 1ns / 1ps
// ============================================================
// AXI4-Lite wrapper around cnn_top.
//
// Register map (word-aligned, byte offsets):
//   0x00  CONTROL  (write) bit0 = start pulse, bit1 = reset image pointer
//   0x04  STATUS   (read)  bit0 = digit_valid, bits[4:1] = digit (0-9)
//   0x08  IMG_DATA (write) lower 8 bits = next pixel value.
//         Each write auto-increments an internal pointer (0..783),
//         so software just writes 784 times in a row to load a
//         whole image -- no need for 784 separate addresses.
// ============================================================

module cnn_axi_wrapper #(
    parameter integer C_S_AXI_ADDR_WIDTH = 5,
    parameter integer C_S_AXI_DATA_WIDTH = 32
) (
    input  wire                                  s_axi_aclk,
    input  wire                                  s_axi_aresetn,

    input  wire [C_S_AXI_ADDR_WIDTH-1:0]         s_axi_awaddr,
    input  wire                                  s_axi_awvalid,
    output reg                                   s_axi_awready,

    input  wire [C_S_AXI_DATA_WIDTH-1:0]         s_axi_wdata,
    input  wire [(C_S_AXI_DATA_WIDTH/8)-1:0]     s_axi_wstrb,
    input  wire                                  s_axi_wvalid,
    output reg                                   s_axi_wready,

    output reg  [1:0]                            s_axi_bresp,
    output reg                                   s_axi_bvalid,
    input  wire                                  s_axi_bready,

    input  wire [C_S_AXI_ADDR_WIDTH-1:0]         s_axi_araddr,
    input  wire                                  s_axi_arvalid,
    output reg                                   s_axi_arready,

    output reg  [C_S_AXI_DATA_WIDTH-1:0]         s_axi_rdata,
    output reg  [1:0]                            s_axi_rresp,
    output reg                                   s_axi_rvalid,
    input  wire                                  s_axi_rready
);

    wire clk = s_axi_aclk;
    wire rst = ~s_axi_aresetn;

    // ---------------- the actual CNN core (already proven) -----------
    reg  cnn_start;
    reg  img_wr_en;
    reg  [9:0] img_wr_addr;
    reg  [7:0] img_wr_data;
    wire digit_valid;
    wire [3:0] digit;

    cnn_top core (
        .clk(clk), .rst(rst), .start(cnn_start),
        .img_wr_en(img_wr_en), .img_wr_addr(img_wr_addr), .img_wr_data(img_wr_data),
        .digit_valid(digit_valid), .digit(digit)
    );

    // latch digit_valid/digit into sticky status bits until read/reset
    reg sticky_valid;
    reg [3:0] sticky_digit;
    always @(posedge clk) begin
        if (rst) begin
            sticky_valid <= 0; sticky_digit <= 0;
        end else if (digit_valid) begin
            sticky_valid <= 1; sticky_digit <= digit;
        end
    end

    reg [9:0] img_ptr;

    // ---------------- AXI write channel (address + data) -------------
    reg awdone, wdone;
    wire [C_S_AXI_ADDR_WIDTH-1:0] waddr = s_axi_awaddr;

    always @(posedge clk) begin
        if (rst) begin
            s_axi_awready <= 0; s_axi_wready <= 0;
            s_axi_bvalid  <= 0; s_axi_bresp  <= 0;
            awdone <= 0; wdone <= 0;
            cnn_start <= 0; img_wr_en <= 0; img_ptr <= 0;
        end else begin
            cnn_start <= 0;
            img_wr_en <= 0;

            // accept address
            if (s_axi_awvalid && !awdone) begin
                s_axi_awready <= 1; awdone <= 1;
            end else begin
                s_axi_awready <= 0;
            end

            // accept data
            if (s_axi_wvalid && !wdone) begin
                s_axi_wready <= 1; wdone <= 1;
            end else begin
                s_axi_wready <= 0;
            end

            // once both address and data have arrived, do the write
            if (awdone && wdone && !s_axi_bvalid) begin
                case (waddr[4:2])
                    3'h0: begin // CONTROL
                        if (s_axi_wdata[0]) cnn_start <= 1;
                        if (s_axi_wdata[1]) img_ptr   <= 0;
                    end
                    3'h2: begin // IMG_DATA
                        img_wr_en   <= 1;
                        img_wr_addr <= img_ptr;
                        img_wr_data <= s_axi_wdata[7:0];
                        img_ptr     <= img_ptr + 1;
                    end
                    default: ;
                endcase
                s_axi_bvalid <= 1;
                s_axi_bresp  <= 2'b00;
                awdone <= 0; wdone <= 0;
            end else if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 0;
            end
        end
    end

    // ---------------- AXI read channel --------------------------------
    always @(posedge clk) begin
        if (rst) begin
            s_axi_arready <= 0; s_axi_rvalid <= 0; s_axi_rresp <= 0; s_axi_rdata <= 0;
        end else begin
            if (s_axi_arvalid && !s_axi_rvalid && !s_axi_arready) begin
                s_axi_arready <= 1;
            end else begin
                s_axi_arready <= 0;
            end

            if (s_axi_arready) begin
                case (s_axi_araddr[4:2])
                    3'h1: s_axi_rdata <= {27'd0, sticky_digit, sticky_valid}; // STATUS
                    default: s_axi_rdata <= 32'd0;
                endcase
                s_axi_rvalid <= 1;
                s_axi_rresp  <= 2'b00;
            end else if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 0;
            end
        end
    end

endmodule
