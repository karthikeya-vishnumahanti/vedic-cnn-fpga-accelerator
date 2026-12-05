`timescale 1ns / 1ps
module tb_conv2_parallel;

    reg clk = 0;
    reg rst, start;
    wire done, out_valid;
    wire [5:0] out_addr;
    wire signed [31:0] out_f0, out_f1, out_f2, out_f3, out_f4, out_f5, out_f6, out_f7;
    wire signed [31:0] out_f8, out_f9, out_f10, out_f11, out_f12, out_f13, out_f14, out_f15;

    conv2_engine_parallel dut (
        .clk(clk), .rst(rst), .start(start), .done(done),
        .out_addr(out_addr),
        .out_f0(out_f0), .out_f1(out_f1), .out_f2(out_f2), .out_f3(out_f3),
        .out_f4(out_f4), .out_f5(out_f5), .out_f6(out_f6), .out_f7(out_f7),
        .out_f8(out_f8), .out_f9(out_f9), .out_f10(out_f10), .out_f11(out_f11),
        .out_f12(out_f12), .out_f13(out_f13), .out_f14(out_f14), .out_f15(out_f15),
        .out_valid(out_valid)
    );

    always #5 clk = ~clk;

    // golden: 1024 values = 64 positions x 16 filters
    reg signed [31:0] golden [0:1023];
    initial $readmemh("conv2_golden.mem", golden);

    integer errors = 0;
    integer checked = 0;

    task check(input signed [31:0] hw_val, input integer filt);
        reg signed [31:0] gold_val;
        begin
            gold_val = golden[out_addr*16 + filt];
            checked = checked + 1;
            if (hw_val !== gold_val) begin
                errors = errors + 1;
                if (errors <= 5)
                    $display("MISMATCH pos=%0d filter=%0d: hw=%0d golden=%0d",
                              out_addr, filt, hw_val, gold_val);
            end
        end
    endtask

    always @(posedge clk) begin
        if (out_valid) begin
            check(out_f0, 0);  check(out_f1, 1);   check(out_f2, 2);   check(out_f3, 3);
            check(out_f4, 4);  check(out_f5, 5);   check(out_f6, 6);   check(out_f7, 7);
            check(out_f8, 8);  check(out_f9, 9);   check(out_f10, 10); check(out_f11, 11);
            check(out_f12, 12);check(out_f13, 13); check(out_f14, 14); check(out_f15, 15);
        end
    end

    initial begin
        rst = 1; start = 0;
        @(posedge clk); @(posedge clk);
        rst = 0;
        @(posedge clk);
        start = 1;
        @(posedge clk);
        start = 0;

        wait (done);
        @(posedge clk);

        $display("");
        $display("Checked %0d values (64 positions x 16 filters)", checked);
        if (errors == 0)
            $display("PASS: all 1024 conv2 outputs match the golden reference exactly");
        else
            $display("FAIL: %0d mismatches found", errors);

        $finish;
    end

    initial begin
        #2000000;
        $display("TIMEOUT");
        $finish;
    end

endmodule
