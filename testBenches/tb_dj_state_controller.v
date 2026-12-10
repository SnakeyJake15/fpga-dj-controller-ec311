`timescale 1ns / 1ps

module tb_dj_state_controller;

    // 1. Testbench Signals
    reg         clk;
    reg         fsm_busy;
    reg  [15:0] sw_clean;
    reg  [15:0] sw_pulse;
    reg  [4:0]  btn_clean;
    reg  [4:0]  btn_pulse;

    wire        midi_trigger;
    wire [7:0]  midi_id;
    wire [7:0]  midi_val;
    wire [1:0]  current_mode;
    wire [7:0]  display_val;

    // 2. Instantiate the Updated DJ State Controller
    dj_state_controller uut (
        .clk          (clk),
        .fsm_busy     (fsm_busy),
        .sw_clean     (sw_clean),
        .sw_pulse     (sw_pulse),
        .btn_clean    (btn_clean),
        .btn_pulse    (btn_pulse),
        .midi_trigger (midi_trigger),
        .midi_id      (midi_id),
        .midi_val     (midi_val),
        .current_mode (current_mode),
        .display_val  (display_val)
    );

    // 3. 100 MHz Clock (10 ns period)
    always #5 clk = ~clk;

    // 4. Stimulus Sequence
    initial begin
        clk       = 0;
        fsm_busy  = 0;
        sw_clean  = 16'd0;
        sw_pulse  = 16'd0;
        btn_clean = 5'd0;
        btn_pulse = 5'd0;

        #30;

        // -------------------------------------------------------------
        // TEST 1: Mode 00 -> Mute Vocal Stem (SW[0] goes 1 -> 0)
        // Expected: midi_id = 16, midi_val = 0, display_val = 0
        // -------------------------------------------------------------
        sw_clean[15:14] = 2'b00;
        sw_clean[0]     = 1'b0;
        sw_pulse[0]     = 1'b1;
        #10;
        sw_pulse[0]     = 1'b0;
        #40;

        // -------------------------------------------------------------
        // TEST 2: Mode 01 -> Set High EQ to 8 (4'b1000) & Volume Down
        // Expected: Mode switch does NOT trigger; EQ -> ID 23, Val 67
        //           Volume Down -> ID 26, display_val 95, midi_val 120
        // -------------------------------------------------------------
        sw_clean[15:14] = 2'b01;
        #20; // Verify no false trigger on mode change

        sw_clean[3:0]   = 4'b1000;
        sw_pulse[0]     = 1'b1;
        #10;
        sw_pulse[0]     = 1'b0;
        #40;

        btn_pulse[2]    = 1'b1; // BTND (Volume -5%)
        #10;
        btn_pulse[2]    = 1'b0;
        #40;

        // -------------------------------------------------------------
        // TEST 3: Mode 11 -> Key/Pitch Down Press & Release (BTNL = bit 1)
        // Expected: Press -> ID 32, Val 127, display_val 1
        //           Release -> ID 32, Val 0, display_val 1
        // -------------------------------------------------------------
        sw_clean[15:14] = 2'b11;
        #20;
        btn_clean[1]    = 1'b1; // Hold BTNL
        #30;
        btn_clean[1]    = 1'b0; // Release BTNL
        #40;

        // -------------------------------------------------------------
        // TEST 4: Mode 10 -> Press BTNC (bit 4) for 13-Step Reset All
        // Expected: 13 pulses of midi_trigger across IDs 16..31
        // -------------------------------------------------------------
        sw_clean[15:14] = 2'b10;
        #20;
        btn_pulse[4]    = 1'b1;
        #10;
        btn_pulse[4]    = 1'b0;

        #350; // Wait for all 13 reset packets to finish
        $stop;
    end

endmodule