`timescale 1ns / 1ps
// ============================================================
// Generic fully-connected (dense) layer engine.
//
// Unlike conv layers (which slide a small window over an image),
// an FC layer connects EVERY input to EVERY output -- each
// output is: sum over all inputs of (input * that input's own
// weight for this output) + bias.
//
// This one MAC unit is reused sequentially for every
// input-output pair (IN_DIM x OUT_DIM multiply-accumulates
// total). Same building block (mac8_rca) as every other engine
// in this project -- just wired up differently.
//
// Parameters let the SAME code become fc1, fc2, or fc3 by just
// changing the sizes and file names when you instantiate it.
// ============================================================

module fc_engine #(
    parameter IN_DIM  = 256,
    parameter OUT_DIM = 120,
    parameter WFILE   = "fc1_W.mem",   // IN_DIM*OUT_DIM values, row-major (in*OUT_DIM+out)
    parameter BFILE   = "fc1_b.mem",   // OUT_DIM values
    parameter XFILE   = "fc_input.mem" // IN_DIM values (this layer's input activations)
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    output reg          done,
    output reg  [$clog2(OUT_DIM)-1:0] out_addr,
    output reg  signed [31:0] out_data,
    output reg          out_valid
);

    localparam IN_BITS  = $clog2(IN_DIM);
    localparam OUT_BITS = $clog2(OUT_DIM);

    reg signed [7:0]  x_mem [0:IN_DIM-1];
    reg signed [7:0]  w_mem [0:IN_DIM*OUT_DIM-1];
    reg signed [31:0] b_mem [0:OUT_DIM-1];

    initial begin
        $readmemh(XFILE, x_mem);
        $readmemh(WFILE, w_mem);
        $readmemh(BFILE, b_mem);
    end

    reg  signed [7:0] mac_A, mac_B;
    reg               mac_en, mac_rst;
    wire signed [31:0] mac_acc;

    mac8_rca mac_inst (
        .clk(clk), .rst(mac_rst), .en(mac_en),
        .A(mac_A), .B(mac_B), .acc(mac_acc)
    );

    localparam S_IDLE   = 0;
    localparam S_CLEAR  = 1;
    localparam S_TAP    = 2;
    localparam S_FLUSH1 = 3;
    localparam S_FLUSH2 = 4;
    localparam S_STORE  = 5;
    localparam S_NEXT   = 6;
    localparam S_DONE   = 7;

    reg [3:0] state;
    reg [OUT_BITS-1:0] out_i;
    reg [IN_BITS-1:0]  in_i;

    always @(posedge clk) begin
        if (rst) begin
            state     <= S_IDLE;
            out_i     <= 0;
            in_i      <= 0;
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
                        out_i <= 0;
                        state <= S_CLEAR;
                    end
                end

                S_CLEAR: begin
                    mac_rst <= 1;
                    in_i    <= 0;
                    state   <= S_TAP;
                end

                S_TAP: begin
                    mac_rst <= 0;
                    mac_A   <= x_mem[in_i];
                    mac_B   <= w_mem[in_i*OUT_DIM + out_i];
                    mac_en  <= 1;
                    if (in_i == IN_DIM-1) begin
                        state <= S_FLUSH1;
                    end else begin
                        in_i <= in_i + 1;
                    end
                end

                S_FLUSH1: begin
                    mac_en <= 0;
                    state  <= S_FLUSH2;
                end

                S_FLUSH2: begin
                    state <= S_STORE;
                end

                S_STORE: begin
                    out_addr  <= out_i;
                    out_data  <= mac_acc + b_mem[out_i];
                    out_valid <= 1;
                    state     <= S_NEXT;
                end

                S_NEXT: begin
                    if (out_i == OUT_DIM-1) begin
                        state <= S_DONE;
                    end else begin
                        out_i <= out_i + 1;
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
