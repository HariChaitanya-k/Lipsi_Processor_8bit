`timescale 1ns / 1ps
module alu(
    input        clk,
    input        reset,
    input        carry_en,        // update the carry flag when A is written
    input  [7:0] acc_out,
    input  [7:0] rd_data,
    input  [3:0] alu_ctrl,
    output reg [7:0] acc_in
);
    reg c = 1'b0;                 // registered carry/borrow flag
    reg c_next;

    always @(*) begin
        c_next = c;               // default: hold (no latch, no combinational loop)
        case (alu_ctrl)
            4'b0000: {c_next, acc_in} = acc_out + rd_data;        // ADD
            4'b0001: {c_next, acc_in} = acc_out - rd_data;        // SUB
            4'b0010: {c_next, acc_in} = acc_out + rd_data + c;    // ADC
            4'b0011: {c_next, acc_in} = acc_out - rd_data - c;    // SBB
            4'b0100: acc_in = acc_out & rd_data;                  // AND
            4'b0101: acc_in = acc_out | rd_data;                  // OR
            4'b0110: acc_in = acc_out ^ rd_data;                  // XOR
            4'b0111: acc_in = rd_data;                            // LOAD
            4'b1000: acc_in = acc_out << 1'b1;                    // SL
            4'b1001: acc_in = acc_out >> 1'b1;                    // SR
            4'b1010: acc_in = acc_out << 1'b1;                    // ASL
            4'b1011: acc_in = {acc_out[7], acc_out[7:1]};         // ASR (sign bit kept)
            default: acc_in = acc_out;
        endcase
    end

    always @(posedge clk) begin
        if (reset)         c <= 1'b0;
        else if (carry_en) c <= c_next;
    end
endmodule