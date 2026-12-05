`timescale 1ns / 1ps
module tb_conv1_to_fc1;

    reg clk = 0;
    reg rst, start;
    wire done, out_valid;
    wire [6:0] out_addr;
    wire signed [31:0] out_data;

    conv1_to_fc1_top dut (
        .clk(clk), .rst(rst), .start(start), .done(done),
        .img_wr_en(1'b0), .img_wr_addr(10'd0), .img_wr_data(8'd0),
        .out_addr(out_addr), .out_data(out_data), .out_valid(out_valid)
    );

    always #5 clk = ~clk;

    reg signed [31:0] golden [0:119];
    initial $readmemh("conv1_to_fc1_golden.mem", golden);

    integer errors = 0;
    integer checked = 0;

    always @(posedge clk) begin
        if (out_valid) begin
            checked = checked + 1;
            if (out_data !== golden[out_addr]) begin
                errors = errors + 1;
                if (errors <= 5)
                    $display("MISMATCH out=%0d: hw=%0d golden=%0d", out_addr, out_data, golden[out_addr]);
            end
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
        $display("Checked %0d / 120 outputs", checked);
        if (errors == 0)
            $display("PASS: conv1->FC1 fully connected pipeline matches golden exactly");
        else
            $display("FAIL: %0d mismatches found", errors);

        $finish;
    end

    initial begin
        #10000000;
        $display("TIMEOUT");
        $finish;
    end

endmodule
