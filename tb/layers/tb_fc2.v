`timescale 1ns / 1ps
module tb_fc2;

    reg clk = 0;
    reg rst, start;
    wire done, out_valid;
    wire [6:0] out_addr;
    wire signed [31:0] out_data;

    fc_engine #(
        .IN_DIM(120), .OUT_DIM(84),
        .WFILE("fc2_W.mem"), .BFILE("fc2_b.mem"), .XFILE("fc1_q.mem")
    ) dut (
        .clk(clk), .rst(rst), .start(start), .done(done),
        .out_addr(out_addr), .out_data(out_data), .out_valid(out_valid)
    );

    always #5 clk = ~clk;

    reg signed [31:0] golden [0:83];
    initial $readmemh("fc2_golden.mem", golden);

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
        $display("Checked %0d / 84 outputs", checked);
        if (errors == 0)
            $display("PASS: all 84 FC2 outputs match the golden reference exactly");
        else
            $display("FAIL: %0d mismatches found", errors);

        $finish;
    end

    initial begin
        #5000000;
        $display("TIMEOUT");
        $finish;
    end

endmodule
