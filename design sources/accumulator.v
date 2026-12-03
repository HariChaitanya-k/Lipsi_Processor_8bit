`timescale 1ns / 1ps
module accumulator(
    input            clk,        // slow cpu clock
    input            reset,
    input            acc_en,     // from ctrl_unit
    input            io_en,      // from ctrl_unit: IO step
    input      [7:0] I,          // input port
    input      [7:0] acc_in,     // ALU result
    output reg [7:0] O,          // output port (holds last OUT value)
    output reg [7:0] acc_out
);
    // IO step:  io_en=1, acc_en=1 -> IN  (A <= I)
    //           io_en=1, acc_en=0 -> OUT (O <= A)
    // Any other step with acc_en=1 -> A <= ALU result
    always @(posedge clk) begin
        if (reset) begin
            acc_out <= 8'b0;
            O       <= 8'b0;
        end else if (acc_en) begin
            if (io_en) acc_out <= I;
            else       acc_out <= acc_in;
        end else if (io_en) begin
            O <= acc_out;
        end
    end
endmodule