`timescale 1ns / 1ps

module tb_midi_fsm;

    // 1. Testbench Signals
    reg        clk;
    reg        reset;
    reg        trigger;
    reg  [7:0] control_id;
    reg  [7:0] control_val;
    reg        tx_busy;

    wire [7:0] tx_byte;
    wire       tx_start;
    wire       fsm_busy;

    // 2. Instantiate the MIDI FSM
    midi_fsm uut (
        .clk         (clk),
        .reset       (reset),
        .trigger     (trigger),
        .control_id  (control_id),
        .control_val (control_val),
        .tx_busy     (tx_busy),
        .tx_byte     (tx_byte),
        .tx_start    (tx_start),
        .fsm_busy    (fsm_busy)
    );

    // 3. 100 MHz Clock (10 ns period)
    always #5 clk = ~clk;

    // 4. Mock UART Transmitter Behavior
    // Whenever FSM pulses tx_start, pretend UART takes 50 ns to send the byte
    always @(posedge clk) begin
        if (reset) begin
            tx_busy <= 1'b0;
        end else if (tx_start && !tx_busy) begin
            tx_busy <= 1'b1;
            #50; // Simulated UART transmission duration
            tx_busy <= 1'b0;
        end
    end

    // 5. Stimulus Sequence
    initial begin
        clk         = 0;
        reset       = 1;
        trigger     = 0;
        control_id  = 8'd0;
        control_val = 8'd0;

        // Release reset after 20 ns
        #20;
        reset = 0;
        #20;

        // Fire a 1-cycle trigger for High EQ (ID = 23, Value = 67)
        control_id  = 8'd23;
        control_val = 8'd67;
        trigger     = 1'b1;
        #10;
        trigger     = 1'b0;

        // Change inputs mid-flight to prove FSM latched the original values!
        #20;
        control_id  = 8'd99;
        control_val = 8'd99;

        // Wait for all 3 bytes (0xB0 -> 23 -> 67) to finish transmitting
        #250;
        $stop;
    end

endmodule