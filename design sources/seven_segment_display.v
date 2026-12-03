`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 23.10.2026 22:03:10
// Design Name: 
// Module Name: seven_segment_display
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module seven_segment_display (
    input clk,
    input [3:0] d3,
    input [3:0] d2,
    input [3:0] d1,
    input [3:0] d0,
    output reg [6:0] seg,
    output reg [3:0] an,
    output dp
);

    reg [1:0] digit_select;
    reg [3:0] digit_value;

    // Display refresh counter
    reg [16:0] refresh_counter = 0;

    always @(posedge clk) begin
        refresh_counter <= refresh_counter + 1'b1;
    end

    // Select one of the four digits
    always @(*) begin
        digit_select = refresh_counter[16:15];

        case (digit_select)
            2'b00: begin
                an = 4'b0111;
                digit_value = d3;
            end

            2'b01: begin
                an = 4'b1011;
                digit_value =d2;
            end

            2'b10: begin
                an = 4'b1101;
                digit_value = d1;
            end

            2'b11: begin
                an = 4'b1110;
                digit_value = d0;
            end

            default: begin
                an = 4'b1111;
                digit_value = 4'd0;
            end
        endcase

        // Convert BCD digit to seven-segment pattern
        case (digit_value)
        4'd0: seg = 7'b1000000;
        4'd1: seg = 7'b1111001;
        4'd2: seg = 7'b0100100;
        4'd3: seg = 7'b0110000;
        4'd4: seg = 7'b0011001;
        4'd5: seg = 7'b0010010;
        4'd6: seg = 7'b0000010;
        4'd7: seg = 7'b1111000;
        4'd8: seg = 7'b0000000;
        4'd9: seg = 7'b0010000;
        default: seg = 7'b1111111;
        endcase
    end

    // Decimal point OFF
    assign dp = 1'b1;

endmodule
