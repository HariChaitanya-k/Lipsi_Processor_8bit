module mux_2x1(
    output [7:0] y,
    input [7:0] i0,
    input [7:0] i1,
    input s
);
assign y=s ? i1 : i0;
endmodule