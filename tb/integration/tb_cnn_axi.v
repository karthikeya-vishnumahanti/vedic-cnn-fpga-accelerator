`timescale 1ns / 1ps
module tb_cnn_axi;

    reg clk = 0, aresetn = 0;
    always #5 clk = ~clk;

    reg  [4:0] awaddr; reg awvalid; wire awready;
    reg  [31:0] wdata; reg [3:0] wstrb; reg wvalid; wire wready;
    wire [1:0] bresp; wire bvalid; reg bready;
    reg  [4:0] araddr; reg arvalid; wire arready;
    wire [31:0] rdata; wire [1:0] rresp; wire rvalid; reg rready;

    cnn_axi_wrapper dut (
        .s_axi_aclk(clk), .s_axi_aresetn(aresetn),
        .s_axi_awaddr(awaddr), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
        .s_axi_wdata(wdata), .s_axi_wstrb(wstrb), .s_axi_wvalid(wvalid), .s_axi_wready(wready),
        .s_axi_bresp(bresp), .s_axi_bvalid(bvalid), .s_axi_bready(bready),
        .s_axi_araddr(araddr), .s_axi_arvalid(arvalid), .s_axi_arready(arready),
        .s_axi_rdata(rdata), .s_axi_rresp(rresp), .s_axi_rvalid(rvalid), .s_axi_rready(rready)
    );

    // simple blocking AXI-Lite write task
    task axi_write(input [4:0] addr, input [31:0] data);
        begin
            @(posedge clk); #1;
            awaddr = addr; awvalid = 1; wdata = data; wstrb = 4'hF; wvalid = 1; bready = 1;
            @(posedge clk); #1;
            while (!(awready && wready)) begin @(posedge clk); #1; end
            @(posedge clk); #1;
            awvalid = 0; wvalid = 0;
            while (!bvalid) begin @(posedge clk); #1; end
            @(posedge clk); #1;
        end
    endtask

    task axi_read(input [4:0] addr, output [31:0] data);
        begin
            @(posedge clk); #1;
            araddr = addr; arvalid = 1; rready = 1;
            @(posedge clk); #1;
            while (!arready) begin @(posedge clk); #1; end
            @(posedge clk); #1;
            arvalid = 0;
            while (!rvalid) begin @(posedge clk); #1; end
            data = rdata;
            @(posedge clk); #1;
        end
    endtask

    reg [7:0] image_from_file [0:783];
    initial $readmemh("test_image.mem", image_from_file);

    integer i;
    reg [31:0] status;
    initial begin
        awaddr=0; awvalid=0; wdata=0; wstrb=0; wvalid=0; bready=0;
        araddr=0; arvalid=0; rready=0;

        aresetn = 0;
        repeat (5) @(posedge clk);
        aresetn = 1;
        repeat (2) @(posedge clk);

        // reset image pointer (CONTROL bit1), then write all 784 pixels
        axi_write(5'h00, 32'h2);
        for (i = 0; i < 784; i = i + 1)
            axi_write(5'h08, {24'd0, image_from_file[i]});

        // pulse start (CONTROL bit0)
        axi_write(5'h00, 32'h1);

        // poll STATUS until digit_valid
        status = 0;
        while (status[0] == 0) begin
            axi_read(5'h04, status);
        end

        $display("");
        $display("========================================");
        $display("  AXI STATUS register = 0x%08h", status);
        $display("  Predicted digit (via AXI read): %0d", status[4:1]);
        if (status[4:1] == 7)
            $display("  PASS: AXI-Lite wrapper works end-to-end");
        else
            $display("  FAIL: expected 7");
        $display("========================================");

        $finish;
    end

    initial begin
        #30000000;
        $display("TIMEOUT");
        $finish;
    end

endmodule
