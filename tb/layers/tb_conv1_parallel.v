`timescale 1ns / 1ps
module tb_conv1_parallel;

    reg clk = 0;
    reg rst, start;
    wire done, out_valid;
    wire [9:0] out_addr;
    wire signed [31:0] out_f0, out_f1, out_f2, out_f3, out_f4, out_f5;

    conv1_engine_parallel dut (
        .clk(clk), .rst(rst), .start(start), .done(done),
        .img_wr_en(1'b0), .img_wr_addr(10'd0), .img_wr_data(8'd0),
        .out_addr(out_addr),
        .out_f0(out_f0), .out_f1(out_f1), .out_f2(out_f2),
        .out_f3(out_f3), .out_f4(out_f4), .out_f5(out_f5),
        .out_valid(out_valid)
    );

    always #5 clk = ~clk;

    // golden: 3456 values = 576 positions x 6 filters, packed f0..f5 per position
    reg signed [31:0] golden [0:3455];
    initial $readmemh("conv1_all_golden.mem", golden);

    integer errors = 0;
    integer checked = 0;

    task check(input signed [31:0] hw_val, input signed [31:0] gold_val, input integer filt);
        begin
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
            check(out_f0, golden[out_addr*6 + 0], 0);
            check(out_f1, golden[out_addr*6 + 1], 1);
            check(out_f2, golden[out_addr*6 + 2], 2);
            check(out_f3, golden[out_addr*6 + 3], 3);
            check(out_f4, golden[out_addr*6 + 4], 4);
            check(out_f5, golden[out_addr*6 + 5], 5);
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
        $display("Checked %0d values (576 positions x 6 filters)", checked);
        if (errors == 0)
            $display("PASS: all 3456 conv1 outputs (all 6 filters) match the golden reference exactly");
        else
            $display("FAIL: %0d mismatches found", errors);

        $finish;
    end

    initial begin
        #500000;
        $display("TIMEOUT");
        $finish;
    end

endmodule
