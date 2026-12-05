`timescale 1ns / 1ps
module tb_cnn_top;

    reg clk = 0;
    reg rst, start;
    wire digit_valid;
    wire [3:0] digit;

    cnn_top dut (
        .clk(clk), .rst(rst), .start(start),
        .img_wr_en(1'b0), .img_wr_addr(10'd0), .img_wr_data(8'd0),
        .digit_valid(digit_valid), .digit(digit)
    );

    always #5 clk = ~clk;

    initial begin
        rst = 1; start = 0;
        @(posedge clk); @(posedge clk);
        rst = 0;
        @(posedge clk);
        start = 1;
        @(posedge clk);
        start = 0;

        wait (digit_valid);
        @(posedge clk);

        $display("");
        $display("========================================");
        $display("  HARDWARE PREDICTED DIGIT: %0d", digit);
        $display("  (true label for this test image: 7)");
        if (digit == 7)
            $display("  PASS: complete pipeline correctly predicts 7");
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
