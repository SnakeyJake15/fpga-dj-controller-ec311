module uart_tx #(
    parameter DIVISOR = 868 //sets clk time to 115,200 (ticks per second)
)(
    input clk,
    input rst,
    input start,
    input [7:0] data,
    output reg serial,
    output reg busy
);

wire tick;

clock_divider #(.DIVISOR(DIVISOR)) CD1 (
    .clk_in(clk),
    .rst(rst),
    .tick(tick)
);

localparam IDLE = 2'b00;
localparam START = 2'b01;
localparam DATA = 2'b10;
localparam STOP = 2'b11;

reg [1:0] state = IDLE;
reg [2:0] bit_pos = 3'd0;
reg [7:0] data_held = 8'd0;

always @(posedge clk) begin
    if(rst) begin
        state <= IDLE;
        serial <= 1'b1;
        busy <= 1'b0;
        bit_pos <= 3'd0;
        data_held <= 8'd0;
    end else begin
        case(state)
            IDLE: begin
                serial <= 1'b1;
                busy <= 1'b0;
                if(start) begin
                    data_held <= data;
                    busy <= 1'b1;
                    state <= START;
                end
            end
            START: if (tick) begin
                bit_pos <= 3'd0;
                serial <= 1'b0;
                state <= DATA;
            end
            DATA: if (tick) begin
               busy <= 1'b1;
               serial <= data_held[bit_pos];
                if(bit_pos < 3'd7) begin
                    bit_pos <= bit_pos + 1'd1;
                end else begin
                    bit_pos <= 3'd0;
                    state <= STOP;
                end
            end
            STOP: if (tick) begin
                busy <= 1'b0;
                serial <= 1'b1;
                state <= IDLE;
            end
            default: state <= IDLE;
        endcase
    end
end
endmodule