module seven_seg_controller (
    input  wire       clk,
    input  wire [1:0] mode,        // SW[15:14] -> Rightmost 2 digits
    input  wire [7:0] value,       // Active parameter value -> Leftmost 3 digits
    output reg  [7:0] an,          // Active-low digit enables AN[7:0]
    output reg  [6:0] seg          // Active-low segments CG..CA
);
    reg [19:0] refresh_cnt = 20'd0;
    always @(posedge clk) refresh_cnt <= refresh_cnt + 20'd1;

    wire [2:0] active_digit = refresh_cnt[19:17]; // ~760 Hz full scan

    // Extract decimal digits for value (0-127)
    wire [3:0] val_hundreds = value / 8'd100;
    wire [3:0] val_tens     = (value % 8'd100) / 8'd10;
    wire [3:0] val_ones     = value % 8'd10;

    reg [3:0] hex_digit;
    reg       blank;

    always @(*) begin
        an = 8'b11111111;
        an[active_digit] = 1'b0;
        blank = 1'b0;
        hex_digit = 4'd0;

        case (active_digit)
            3'd7: begin hex_digit = val_hundreds; blank = (val_hundreds == 4'd0); end
            3'd6: begin hex_digit = val_tens;     blank = (val_hundreds == 4'd0 && val_tens == 4'd0); end
            3'd5: begin hex_digit = val_ones;     blank = 1'b0; end
            3'd1: begin hex_digit = {3'd0, mode[1]}; end // Mode MSB
            3'd0: begin hex_digit = {3'd0, mode[0]}; end // Mode LSB
            default: blank = 1'b1;                       // Middle digits off
        endcase
    end

    always @(*) begin
        if (blank) begin
            seg = 7'b1111111;
        end else begin
            case (hex_digit)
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
    end
endmodule