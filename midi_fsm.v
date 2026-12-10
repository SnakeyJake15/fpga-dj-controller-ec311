module midi_fsm (
    input  wire       clk,          // 100 MHz system clock
    input  wire       reset,        // Synchronous reset
    input  wire       trigger,      // 1-cycle pulse from state controller
    input  wire [7:0] control_id,   // MIDI CC ID
    input  wire [7:0] control_val,  // MIDI CC Value (0-127)
    input  wire       tx_busy,      // High while UART is transmitting a byte
    output reg  [7:0] tx_byte,      // Byte to transmit
    output reg        tx_start,     // 1-cycle strobe to start UART TX
    output wire       fsm_busy      // High whenever FSM is not in IDLE
);
    localparam STATE_0_IDLE    = 3'b000;
    localparam STATE_1_LOAD_B1 = 3'b001;
    localparam STATE_2_WAIT_B1 = 3'b010;
    localparam STATE_3_LOAD_B2 = 3'b011;
    localparam STATE_4_WAIT_B2 = 3'b100;
    localparam STATE_5_LOAD_B3 = 3'b101;
    localparam STATE_6_WAIT_B3 = 3'b110;

    reg [2:0] state, next_state;
    reg [7:0] latched_id, latched_val;

    assign fsm_busy = (state != STATE_0_IDLE);

    // 1. Sequential State & Data Latching
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state       <= STATE_0_IDLE;
            latched_id  <= 8'd0;
            latched_val <= 8'd0;
        end else begin
            state <= next_state;
            if (state == STATE_0_IDLE && trigger) begin
                latched_id  <= control_id;
                latched_val <= control_val;
            end
        end
    end

    // 2. Combinational Next-State & Handshake Logic
    always @(*) begin
        next_state = state;
        tx_byte    = 8'h00;
        tx_start   = 1'b0;

        case (state)
            STATE_0_IDLE: begin
                if (trigger) next_state = STATE_1_LOAD_B1;
            end
            STATE_1_LOAD_B1: begin
                tx_byte  = 8'hB0; // Byte 1: MIDI Control Change Header
                tx_start = 1'b1;
                if (tx_busy) next_state = STATE_2_WAIT_B1; // Wait until UART accepts byte
            end
            STATE_2_WAIT_B1: begin
                tx_byte = 8'hB0;
                if (!tx_busy) next_state = STATE_3_LOAD_B2; // Byte 1 finished!
            end
            STATE_3_LOAD_B2: begin
                tx_byte  = latched_id; // Byte 2: Control ID
                tx_start = 1'b1;
                if (tx_busy) next_state = STATE_4_WAIT_B2;
            end
            STATE_4_WAIT_B2: begin
                tx_byte = latched_id;
                if (!tx_busy) next_state = STATE_5_LOAD_B3; // Byte 2 finished!
            end
            STATE_5_LOAD_B3: begin
                tx_byte  = latched_val; // Byte 3: Control Value
                tx_start = 1'b1;
                if (tx_busy) next_state = STATE_6_WAIT_B3;
            end
            STATE_6_WAIT_B3: begin
                tx_byte = latched_val;
                if (!tx_busy) next_state = STATE_0_IDLE; // Packet complete!
            end
            default: next_state = STATE_0_IDLE;
        endcase
    end
endmodule