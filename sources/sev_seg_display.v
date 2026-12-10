`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/06/2026 04:51:40 PM
// Design Name: 
// Module Name: sev_seg_display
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

`timescale 1ns / 1ps

module seven_seg_display (
    input  wire       clk,
    input  wire [1:0] mode,    // SW[15:14]
    input  wire [7:0] value,   // last changed value (0-127)
    output reg  [7:0] an,      // active low
    output reg  [6:0] seg      // active low, {g,f,e,d,c,b,a}
);

    // cycle through the 8 digits fast enough that they all look on
    reg [19:0] count = 20'd0;
    always @(posedge clk)
        count <= count + 1'b1;

    wire [2:0] digit = count[19:17];

    wire [3:0] hundreds = value / 100;
    wire [3:0] tens     = (value / 10) % 10;
    wire [3:0] ones     = value % 10;

    reg [3:0] num;
    reg       on;

    always @(*) begin
        num = 4'd0;
        on  = 1'b0;
        case (digit)
            3'd7: begin num = hundreds;      on = (hundreds != 0); end
            3'd6: begin num = tens;          on = (hundreds != 0 || tens != 0); end
            3'd5: begin num = ones;          on = 1'b1; end
            3'd1: begin num = {3'b0, mode[1]}; on = 1'b1; end
            3'd0: begin num = {3'b0, mode[0]}; on = 1'b1; end
            default: on = 1'b0;   // digits 4-2 stay off
        endcase

        an = 8'b11111111;
        if (on)
            an[digit] = 1'b0;
    end

    always @(*) begin
        case (num)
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

endmodule