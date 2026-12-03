`timescale 1ns / 1ps
// Divided clock for the CPU: 100 MHz / DIV  (DIV = 100_000_000 -> 1 Hz).
// clk_out is a 50 % duty square wave.
// While reset is held, clk_out toggles every fast clock so the CPU
// registers (synchronous reset) are reset immediately, even at 1 Hz.
module clock_divider #(
    parameter DIV = 100_000_000
)(
    input      clk,        // 100 MHz board clock
    input      reset,
    output reg clk_out     // slow CPU clock
);
    localparam integer HALF = DIV / 2;
    reg [31:0] count = 0;
    initial clk_out = 1'b0;

    always @(posedge clk) begin
        if (reset) begin
            count   <= 0;
            clk_out <= ~clk_out;
        end else if (count == HALF - 1) begin
            count   <= 0;
            clk_out <= ~clk_out;
        end else begin
            count   <= count + 1'b1;
        end
    end
endmodule