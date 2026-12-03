`timescale 1ns / 1ps
module cpu #(
    parameter DIV = 100_000_000
)(
    input        clk,
    input        reset,
    input [7:0] I,
    output [7:0] O,
    input  [3:0] N,
    output [6:0] seg,
    output [3:0] an,
    output       dp
);
    wire        cpu_clk;          // 1 Hz CPU clock
    wire        io_en;
    wire [1:0]  mux_pc_rd;
    wire        mux_wr_addr, mux_wr_data, pc_en, acc_en, fetch, small_address, wr_rd;
    wire [3:0]  alu_ctrl;
    wire [7:0]  instruction, acc_out, r2_out;
    wire [3:0]  thousands, hundreds, tens, ones;

    clock_divider #(.DIV(DIV)) cd (.clk(clk), .reset(reset), .clk_out(cpu_clk));

    binary_to_bcd b2b (
        .binary({24'b0, r2_out}),
        .thousands(thousands), .hundreds(hundreds), .tens(tens), .ones(ones)
    );

    seven_segment_display ssd (
        .clk(clk),
        .d3(thousands), .d2(hundreds), .d1(tens), .d0(ones),
        .seg(seg), .an(an), .dp(dp)
    );

    ctrl_unit cu (
        .clk(cpu_clk), .reset(reset), .io_en(io_en),
        .A(acc_out), .instruction(instruction),
        .mux_pc_rd(mux_pc_rd), .mux_wr_addr(mux_wr_addr), .mux_wr_data(mux_wr_data),
        .pc_en(pc_en), .acc_en(acc_en), .fetch(fetch),
        .small_address(small_address), .wr_rd(wr_rd), .alu_ctrl(alu_ctrl)
    );

    Datapath dpath (
        .clk(cpu_clk), .reset(reset), .N(N), .io_en(io_en),.I(I),.O(O),
        .wr_rd(wr_rd), .fetch(fetch), .small_address(small_address),
        .mux_pc_rd(mux_pc_rd), .mux_wr_addr(mux_wr_addr), .mux_wr_data(mux_wr_data),
        .pc_en(pc_en), .acc_en(acc_en), .alu_ctrl(alu_ctrl),
        .acc_out(acc_out), .rd_data(instruction), .r2_out(r2_out)
    );
endmodule