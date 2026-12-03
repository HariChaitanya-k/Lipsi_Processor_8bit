module add1(output [7:0] pc_plus1,
    input [7:0] pc_out);
assign pc_plus1=pc_out+1'b1;
endmodule