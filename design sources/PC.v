`timescale 1ns / 1ps
module pc(
    output reg [7:0] pc_out,
    input  [7:0] pc_in,
    input        clk,        // slow cpu clock
    input        reset,
    input        pc_en
);
always @(posedge clk) begin
    if (reset)       pc_out <= 8'b0;
    else if (pc_en)  pc_out <= pc_in;
end
endmodule