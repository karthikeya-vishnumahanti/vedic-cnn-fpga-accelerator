`timescale 1ns / 1ps
// Proves the NEW image-write interface works: instead of relying on
// $readmemh loading a fixed image, this testbench writes the image
// in pixel-by-pixel through img_wr_en/img_wr_addr/img_wr_data --
// exactly the way the AXI interface will do it later -- and checks
// the answer is still correct.
module tb_cnn_top_writable;

    reg clk = 0;
    reg rst, start;
    reg img_wr_en;
    reg [9:0] img_wr_addr;
    reg [7:0] img_wr_data;
    wire digit_valid;
    wire [3:0] digit;

    cnn_top dut (
        .clk(clk), .rst(rst), .start(start),
        .img_wr_en(img_wr_en), .img_wr_addr(img_wr_addr), .img_wr_data(img_wr_data),
        .digit_valid(digit_valid), .digit(digit)
    );

    always #5 clk = ~clk;

    // load the same real test image, but from a plain memory array in
    // the testbench, then WRITE it in through the new interface --
    // simulating what an AXI write from the ARM processor will do
    reg [7:0] image_from_file [0:783];
    initial $readmemh("test_image.mem", image_from_file);

    integer i;
    initial begin
        rst = 1; start = 0; img_wr_en = 0; img_wr_addr = 0; img_wr_data = 0;
        @(posedge clk); @(posedge clk);
        rst = 0;

        // write all 784 pixels in, one per cycle, through the new port
        // (small #1 delay avoids a race between this testbench setting
        // values and the DUT's own clocked write logic sampling them --
        // same fix as the very first MAC testbench needed)
        for (i = 0; i < 784; i = i + 1) begin
            @(posedge clk); #1;
            img_wr_en   = 1;
            img_wr_addr = i;
            img_wr_data = image_from_file[i];
        end
        @(posedge clk); #1;
        img_wr_en = 0;

        @(posedge clk);
        start = 1;
        @(posedge clk);
        start = 0;

        wait (digit_valid);
        @(posedge clk);

        $display("");
        $display("========================================");
        $display("  Image loaded via WRITE INTERFACE (not a fixed file)");
        $display("  HARDWARE PREDICTED DIGIT: %0d", digit);
        if (digit == 7)
            $display("  PASS: runtime-loaded image still gives the correct answer");
        else
            $display("  FAIL: expected 7, got %0d", digit);
        $display("========================================");

        $finish;
    end

    initial begin
        #20000000;
        $display("TIMEOUT");
        $finish;
    end

endmodule
