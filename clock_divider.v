`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/08/2026 02:10:51 PM
// Design Name: 
// Module Name: clock-divider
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


module clock_divider #(
    parameter DIVISOR = 100_000_000
    )(
    input clk_in,
    input rst,
    output reg tick = 1'b0
    );
    reg[31:0] counter = 32'd0;
    
    always @(posedge clk_in) begin
        tick <= 1'b0;
        if(rst) begin
            counter <= 32'd0;
        end else if(counter >= DIVISOR - 1) begin
            counter <= 32'd0;
            tick <= 1'b1;
        end else begin
            counter <= counter + 32'd1;
        end
    end
endmodule

// https://www.fpga4student.com/2017/08/verilog-code-for-clock-divider-on-fpga.html
