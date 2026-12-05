`timescale 1ns / 1ps
module tb_argmax;

    reg clk = 0;
    reg rst, load, finish;
    reg [3:0] addr;
    reg signed [31:0] in_val;
    wire [3:0] digit;
    wire valid;

    argmax10 dut (
        .clk(clk), .rst(rst), .load(load), .addr(addr), .in_val(in_val),
        .finish(finish), .digit(digit), .valid(valid)
    );

    always #5 clk = ~clk;

    reg signed [31:0] logits [0:9];
    initial $readmemh("fc3_golden.mem", logits);

    integer i;
    initial begin
        rst = 1; load = 0; finish = 0; addr = 0; in_val = 0;
        @(posedge clk); @(posedge clk);
        rst = 0;

        for (i = 0; i < 10; i = i + 1) begin
            @(posedge clk);
            addr   = i;
            in_val = logits[i];
            load   = 1;
            @(posedge clk);
            load = 0;
        end

        @(posedge clk);
        finish = 1;
        @(posedge clk);
        finish = 0;
        @(posedge clk);

        $display("");
        $display("Predicted digit: %0d", digit);
        if (digit == 7)
            $display("PASS: argmax correctly picked digit 7 (the true label)");
        else
            $display("FAIL: expected 7, got %0d", digit);

        $finish;
    end

endmodule
