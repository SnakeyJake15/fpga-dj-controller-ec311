`timescale 1ns / 1ps

module seven_seg_controller_tb;

    reg        clk = 0;
    reg  [1:0] mode;
    reg  [7:0] value;
    wire [7:0] an;
    wire [6:0] seg;

    seven_seg_controller uut (
        .clk(clk), .mode(mode), .value(value), .an(an), .seg(seg)
    );

    always #5 clk = ~clk;   // 100 MHz

    // turn seg pattern back into a number so the log is readable
    function [3:0] decode;
        input [6:0] s;
        case (s)
            7'b1000000: decode = 0;
            7'b1111001: decode = 1;
            7'b0100100: decode = 2;
            7'b0110000: decode = 3;
            7'b0011001: decode = 4;
            7'b0010010: decode = 5;
            7'b0000010: decode = 6;
            7'b1111000: decode = 7;
            7'b0000000: decode = 8;
            7'b0010000: decode = 9;
            default:    decode = 15;
        endcase
    endfunction

    // print each digit as the scan reaches it
    always @(an)
        if (an != 8'hFF)
            $display("t=%0t  mode=%b value=%0d  an=%b  shows %0d", $time, mode, value, an, decode(seg));

    initial begin
        mode = 2'b00; value = 8'd1;    #(10 * 1048576);   // stem on
        mode = 2'b01; value = 8'd100;  #(10 * 1048576);   // volume max
        mode = 2'b10; value = 8'd68;   #(10 * 1048576);   // filter
        mode = 2'b11; value = 8'd127;  #(10 * 1048576);   // bpm max
        $finish;
    end

endmodule
