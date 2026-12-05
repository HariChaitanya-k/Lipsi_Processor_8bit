`timescale 1ns / 1ps

module tb_lipsi_r2;

    // Inputs
    reg clk;
    reg reset;
    reg [7:0] I;
    reg [3:0] N;

    // Outputs
    wire [7:0] O;
    wire [6:0] seg;
    wire [3:0] an;
    wire dp;

    // Instantiate cpu with DIV = 2 for fast simulation
    cpu #(.DIV(2)) uut (
        .clk(clk),
        .reset(reset),
        .I(I),
        .O(O),
        .N(N),
        .seg(seg),
        .an(an),
        .dp(dp)
    );

    // 100 MHz clock (10 ns period)
    always #5 clk = ~clk;

    // Monitor r2_out, acc_out, and BCD digits directly from cpu wires
    initial begin
        $display("Time(ns) | N | acc_out | r2_out (Dec / Hex) | BCD (Th H T O)");
        $display("---------------------------------------------------------------");
        $monitor("%8t | %d |  0x%h   |   %3d   (0x%h)    |  %d %d %d %d",
                 $time,
                 N,
                 uut.acc_out,
                 uut.r2_out,
                 uut.r2_out,
                 uut.thousands,
                 uut.hundreds,
                 uut.tens,
                 uut.ones);
    end

    initial begin
        // Dump waveforms for GTKWave (optional)
        $dumpfile("lipsi_tb.vcd");
        $dumpvars(0, tb_lipsi_r2);

        // Initialize
        clk = 0;
        reset = 1;
        I = 8'h00;
        N = 4'd6;   // Test N = 6 -> Expected r2_out = 8

        #40;
        reset = 0;

        // Run long enough for N = 6 Fibonacci loop to finish (~250 CPU clocks)
        #15000;
        $display("---------------------------------------------------------------");
        $display("Result for N = %d -> r2_out = %d (0x%h)", N, uut.r2_out, uut.r2_out);

        // Test N = 8 -> Expected r2_out = 21
        reset = 1;
        N = 4'd12;
        #40;
        reset = 0;

        #20000;
        $display("---------------------------------------------------------------");
        $display("Result for N = %d -> r2_out = %d (0x%h)", N, uut.r2_out, uut.r2_out);

        $finish;
    end

endmodule
