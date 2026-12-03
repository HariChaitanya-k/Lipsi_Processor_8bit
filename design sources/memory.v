`timescale 1ns / 1ps
module memory(
    input        clk,          // slow 1 Hz cpu clock
    input        reset,
    input        wr_rd,
    input        fetch,
    input  [3:0] N,
    input        small_address,
    output reg [7:0] rd_data,
    output [7:0] r2_out,          // register r2 (holds the Fibonacci number)
    input  [7:0] rd_addr,
    input  [7:0] wr_data,
    input  [7:0] wr_addr
);
    integer i;
    reg [7:0] mem [511:0];
    assign r2_out = mem[9'd2];

    always @(posedge clk) begin
        if (reset) begin
            // data memory (0..255)
            mem[9'd0] <= 8'd0;          // r0
            mem[9'd1] <= 8'd1;          // r1
            mem[9'd2] <= 8'd0;          // r2
            mem[9'd3] <= {4'b0, N};     // r3 = N
            mem[9'd4] <= 8'd1;          // r4 = 1
            for (i = 5; i < 256; i = i + 1) mem[i] <= 8'd0;

            // program memory (256..511) : fibonacci
            mem[9'd256] <= 8'h70;       // ld  r0
            mem[9'd257] <= 8'h01;       // add r1
            mem[9'd258] <= 8'h82;       // st  r2
            mem[9'd259] <= 8'h71;       // ld  r1
            mem[9'd260] <= 8'h80;       // st  r0
            mem[9'd261] <= 8'h72;       // ld  r2
            mem[9'd262] <= 8'h81;       // st  r1
            mem[9'd263] <= 8'h73;       // ld  r3
            mem[9'd264] <= 8'h14;       // sub r4
            mem[9'd265] <= 8'h83;       // st  r3
            mem[9'd266] <= 8'hd2;       // brz
            mem[9'd267] <= 8'h0e;       //   -> pc 14 (= 270)
            mem[9'd268] <= 8'hd3;       // brnz
            mem[9'd269] <= 8'h00;       //   -> pc 0  (= 256)
            mem[9'd270] <= 8'h72;       // ld  r2
            mem[9'd271] <= 8'hff;       // exit

            // first instruction. Must be the constant: reading mem[256] here
            // would return the OLD value because of the non-blocking writes above.
            rd_data <= 8'h70;
        end
        else begin
            if (fetch) begin
                rd_data <= mem[{1'b1, rd_addr}];                  // program memory
            end
            else if (small_address) begin                          // registers r0..r15
                if (wr_rd) mem[{5'b0, wr_addr[3:0]}] <= wr_data;
                else       rd_data <= mem[{5'b0, rd_addr[3:0]}];
            end
            else begin                                             // full data memory
                if (wr_rd) mem[{1'b0, wr_addr}] <= wr_data;
                else       rd_data <= mem[{1'b0, rd_addr}];
            end
        end
     end
  endmodule