`timescale 1ns / 1ps
module Datapath (
    input        clk,
    input        reset,
    input  [3:0] N,
    input        wr_rd,
    input        fetch,
    input        small_address,
    input  [1:0] mux_pc_rd,
    input        mux_wr_addr,
    input        mux_wr_data,
    input        pc_en,
    input        acc_en,
    input  [7:0] I,      
    input  [3:0] alu_ctrl,
    input io_en,
    output [7:0] acc_out,
    output [7:0] rd_data,
    output [7:0] r2_out,
    output [7:0] O
);
    wire [7:0] pc_in, pc_out, pc_plus1, acc_in, wr_addr, wr_data;

    memory m1 (
        .clk(clk), .reset(reset), .N(N),
        .wr_rd(wr_rd), .fetch(fetch), .small_address(small_address),
        .rd_addr(pc_in), .wr_addr(wr_addr), .wr_data(wr_data),
        .rd_data(rd_data), .r2_out(r2_out)
    );

    // write address: 0 or the current rd_data (register number / pointer)
    mux_2x1 mux1 (.i0(8'd0),   .i1(rd_data),  .y(wr_addr), .s(mux_wr_addr));
    // write data: accumulator, or return address (PC+1) for BRL
    mux_2x1 mux2 (.i0(acc_out), .i1(pc_plus1), .y(wr_data), .s(mux_wr_data));

    // read address / next PC: 0, PC+1, A, rd_data
    mux_4x1 mux3 (
        .i0(8'd0), .i1(pc_plus1), .i2(acc_out), .i3(rd_data),
        .y(pc_in), .s1(mux_pc_rd[1]), .s0(mux_pc_rd[0])
    );

    // clk here is the slow 1 Hz cpu clock
     pc p1 (
    .clk(clk), .reset(reset),
    .pc_en(pc_en), .pc_in(pc_in), .pc_out(pc_out)
);
    add1 a1 (.pc_out(pc_out), .pc_plus1(pc_plus1));

  

accumulator acc1 (
    .clk(clk), .reset(reset),
    .acc_en(acc_en), .io_en(io_en),
    .I(I), .O(O),
    .acc_in(acc_in), .acc_out(acc_out)
);

    alu alu1 (
        .clk(clk), .reset(reset), .carry_en(acc_en),
        .acc_out(acc_out), .rd_data(rd_data), .alu_ctrl(alu_ctrl),
        .acc_in(acc_in)
    );
endmodule