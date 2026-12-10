module dj_state_controller ( 
    input  wire        clk,
    input  wire        fsm_busy,      // High while MIDI FSM is transmitting
    input  wire [15:0] sw_clean,
    input  wire [15:0] sw_pulse,
    input  wire [4:0]  btn_clean,     // {BTNC, BTNU, BTND, BTNL, BTNR}
    input  wire [4:0]  btn_pulse,
    output reg         midi_trigger,
    output reg  [7:0]  midi_id,
    output reg  [7:0]  midi_val,
    output wire [1:0]  current_mode,
    output reg  [7:0]  display_val    // Value shown on leftmost 7-seg digits
);
    // Unpack buttons for readability
    wire btnc_p = btn_pulse[4], btnu_p = btn_pulse[3], btnd_p = btn_pulse[2];
    wire btnl_p = btn_pulse[1], btnr_p = btn_pulse[0];
    wire btnl_c = btn_clean[1], btnr_c = btn_clean[0];

    assign current_mode = sw_clean[15:14];

    // Saved parameter state registers (prevents mode-switch bleed)
    reg [3:0]        stem_state;             // {Melodic, Bass, Drums, Vocals}
    reg [6:0]        eq_hi, eq_mid, eq_lo;   // 0-127
    reg [6:0]        vol_pct;                // 0-100 (for display, scaled to 0-127 for MIDI)
    reg [6:0]        flt_lpf, flt_hpf, fx_rev; // 0-127
    reg              is_playing;
    reg [6:0]        bpm_val;                // Centered at 64 (0-127)
    reg [1:0]        pitch_bend_state;       // 00 = idle, 01 = down active, 10 = up active
    reg signed [7:0] key_offset;             // Signed offset from initial song key (0 at load)
    reg signed [7:0] next_key_offset;

    // Temporary calculation variables to prevent 8-bit truncation
    reg [6:0]  next_vol;
    reg [15:0] vol_scaled;

    // Reset-All Sequencer state
    reg       reset_seq_active;
    reg [3:0] reset_step;
    reg       reset_wait;

    // 4-bit (0..15) to 7-bit MIDI (0..127) exact scaling function: (val * 127) / 15
    function [6:0] scale_4_to_7;
        input [3:0] val4;
        reg [10:0] mult;
        begin
            mult = val4 * 11'd127;
            scale_4_to_7 = mult / 11'd15;
        end
    endfunction

    // Helper function to return magnitude (number of keys off from 0)
    function [7:0] abs_key;
        input signed [7:0] val;
        begin
            abs_key = (val < 8'sd0) ? -val : val;
        end
    endfunction

    initial begin
        stem_state = 4'b1111;
        eq_hi = 7'd64; eq_mid = 7'd64; eq_lo = 7'd64;
        vol_pct = 7'd100;
        flt_lpf = 7'd0; flt_hpf = 7'd0; fx_rev = 7'd0;
        is_playing = 1'b0; bpm_val = 7'd64;
        pitch_bend_state = 2'b00;
        key_offset = 8'sd0;
        reset_seq_active = 1'b0; 
        reset_step = 4'd0;
        reset_wait = 1'b0;
        midi_trigger = 1'b0; midi_id = 8'd0; midi_val = 8'd0;
        display_val = 8'd0;
    end

    always @(posedge clk) begin
        midi_trigger <= 1'b0; // Default 1-cycle pulse

        // ---------------------------------------------------------
        // 1. MULTI-PACKET RESET-ALL SEQUENCER (Triggered by BTNC in Mode 10)
        // ---------------------------------------------------------
        if (reset_seq_active) begin
            if (reset_wait) begin
                reset_wait <= 1'b0;
            end else if (!fsm_busy) begin
                midi_trigger <= 1'b1;
                reset_wait   <= 1'b1;

                case (reset_step)
                    4'd0:  begin midi_id <= 8'd16; midi_val <= 8'd127; end // Vocals ON
                    4'd1:  begin midi_id <= 8'd17; midi_val <= 8'd127; end // Drums ON
                    4'd2:  begin midi_id <= 8'd18; midi_val <= 8'd127; end // Bass ON
                    4'd3:  begin midi_id <= 8'd19; midi_val <= 8'd127; end // Melodic ON
                    4'd4:  begin midi_id <= 8'd23; midi_val <= 8'd64;  end // High EQ 50%
                    4'd5:  begin midi_id <= 8'd24; midi_val <= 8'd64;  end // Mid EQ 50%
                    4'd6:  begin midi_id <= 8'd25; midi_val <= 8'd64;  end // Low EQ 50%
                    4'd7:  begin midi_id <= 8'd26; midi_val <= 8'd127; end // Volume 100%
                    4'd8:  begin midi_id <= 8'd27; midi_val <= 8'd0;   end // LPF 0
                    4'd9:  begin midi_id <= 8'd28; midi_val <= 8'd0;   end // HPF 0
                    4'd10: begin midi_id <= 8'd29; midi_val <= 8'd0;   end // Reverb 0
                    4'd11: begin midi_id <= 8'd30; midi_val <= 8'd0;   end // Pause
                    4'd12: begin
                        midi_id <= 8'd31;
                        midi_val <= 8'd64;               // BPM Center
                        reset_seq_active <= 1'b0;
                    end
                    default: reset_seq_active <= 1'b0;
                endcase

                reset_step <= reset_step + 4'd1;
            end
        end
        // ---------------------------------------------------------
        // 2. NORMAL OPERATION (Only reacts when switches/buttons actively move)
        // ---------------------------------------------------------
        else if (!fsm_busy) begin
            case (current_mode)
                // MODE 00: Stems + Cue Points
                2'b00: begin
                    if (sw_pulse[0]) begin // Vocal Stem
                        stem_state[0] <= sw_clean[0];
                        midi_id <= 8'd16; midi_val <= sw_clean[0] ? 8'd127 : 8'd0;
                        display_val <= {7'd0, sw_clean[0]}; midi_trigger <= 1'b1;
                        
                    end else if (sw_pulse[1]) begin // Drum Stem
                        stem_state[1] <= sw_clean[1];
                        midi_id <= 8'd17; midi_val <= sw_clean[1] ? 8'd127 : 8'd0;
                        display_val <= {7'd0, sw_clean[1]}; midi_trigger <= 1'b1;
                        
                    end else if (sw_pulse[2]) begin // Bass Stem
                        stem_state[2] <= sw_clean[2];
                        midi_id <= 8'd18; midi_val <= sw_clean[2] ? 8'd127 : 8'd0;
                        display_val <= {7'd0, sw_clean[2]}; midi_trigger <= 1'b1;
                        
                    end else if (sw_pulse[3]) begin // Melodic Stem
                        stem_state[3] <= sw_clean[3];
                        midi_id <= 8'd19; midi_val <= sw_clean[3] ? 8'd127 : 8'd0;
                        display_val <= {7'd0, sw_clean[3]}; midi_trigger <= 1'b1;
                        
                    end else if (btnc_p) begin // Cue 1
                        midi_id <= 8'd20; midi_val <= 8'd127;
                        display_val <= 8'd1; midi_trigger <= 1'b1;
                        
                    end else if (btnu_p) begin // Cue 2
                        midi_id <= 8'd21; midi_val <= 8'd127;
                        display_val <= 8'd2; midi_trigger <= 1'b1;
                        
                    end else if (btnd_p) begin // Cue 3
                        midi_id <= 8'd22; midi_val <= 8'd127;
                        display_val <= 8'd3; midi_trigger <= 1'b1;
                    end
                end

                // MODE 01: 3-Band EQ + Volume (+/- 5%)
                2'b01: begin
                    if (|sw_pulse[3:0]) begin // High EQ
                        eq_hi <= scale_4_to_7(sw_clean[3:0]);
                        midi_id <= 8'd23;
                        midi_val <= {1'b0, scale_4_to_7(sw_clean[3:0])};
                        display_val <= {1'b0, scale_4_to_7(sw_clean[3:0])};
                        midi_trigger <= 1'b1;
                        
                    end else if (|sw_pulse[7:4]) begin // Mid EQ
                        eq_mid <= scale_4_to_7(sw_clean[7:4]);
                        midi_id <= 8'd24;
                        midi_val <= {1'b0, scale_4_to_7(sw_clean[7:4])};
                        display_val <= {1'b0, scale_4_to_7(sw_clean[7:4])};
                        midi_trigger <= 1'b1;
                        
                    end else if (|sw_pulse[11:8]) begin // Low EQ
                        eq_lo <= scale_4_to_7(sw_clean[11:8]);
                        midi_id <= 8'd25;
                        midi_val <= {1'b0, scale_4_to_7(sw_clean[11:8])};
                        display_val <= {1'b0, scale_4_to_7(sw_clean[11:8])};
                        midi_trigger <= 1'b1;
                        
                    end else if (btnu_p) begin // Volume up (+5%)
                        next_vol = (vol_pct <= 7'd95) ? (vol_pct + 7'd5) : 7'd100;
                        vol_scaled = (next_vol * 16'd127) / 16'd100;
                        vol_pct <= next_vol;
                        midi_id <= 8'd26;
                        midi_val <= vol_scaled[7:0];
                        display_val <= {1'b0, next_vol};
                        midi_trigger <= 1'b1;
                        
                    end else if (btnd_p) begin // Volume down (-5%)
                        next_vol = (vol_pct >= 7'd5) ? (vol_pct - 7'd5) : 7'd0;
                        vol_scaled = (next_vol * 16'd127) / 16'd100;
                        vol_pct <= next_vol;
                        midi_id <= 8'd26;
                        midi_val <= vol_scaled[7:0];
                        display_val <= {1'b0, next_vol};
                        midi_trigger <= 1'b1;
                    end
                end

                // MODE 10: Filters / FX + Global Reset All
                2'b10: begin
                    if (btnc_p) begin
                        stem_state <= 4'b1111;
                        eq_hi <= 7'd64; eq_mid <= 7'd64; eq_lo <= 7'd64;
                        vol_pct <= 7'd100;
                        flt_lpf <= 7'd0; flt_hpf <= 7'd0; fx_rev <= 7'd0;
                        is_playing <= 1'b0; bpm_val <= 7'd64;
                        key_offset <= 8'sd0;
                        display_val <= 8'd0;
                        reset_seq_active <= 1'b1;
                        reset_step <= 4'd0;
                        reset_wait <= 1'b0;
                        
                    end else if (|sw_pulse[3:0]) begin // LPF
                        flt_lpf <= scale_4_to_7(sw_clean[3:0]);
                        midi_id <= 8'd27;
                        midi_val <= {1'b0, scale_4_to_7(sw_clean[3:0])};
                        display_val <= {1'b0, scale_4_to_7(sw_clean[3:0])};
                        midi_trigger <= 1'b1;
                        
                    end else if (|sw_pulse[7:4]) begin // HPF
                        flt_hpf <= scale_4_to_7(sw_clean[7:4]);
                        midi_id <= 8'd28;
                        midi_val <= {1'b0, scale_4_to_7(sw_clean[7:4])};
                        display_val <= {1'b0, scale_4_to_7(sw_clean[7:4])};
                        midi_trigger <= 1'b1;
                        
                    end else if (|sw_pulse[11:8]) begin // Reverb
                        fx_rev <= scale_4_to_7(sw_clean[11:8]);
                        midi_id <= 8'd29;
                        midi_val <= {1'b0, scale_4_to_7(sw_clean[11:8])};
                        display_val <= {1'b0, scale_4_to_7(sw_clean[11:8])};
                        midi_trigger <= 1'b1;
                    end
                end

                // MODE 11: Transport, BPM & Pitch/Key Shift
                2'b11: begin
                    if (btnc_p) begin // Play/pause toggle
                        is_playing <= ~is_playing;
                        midi_id <= 8'd30;
                        midi_val <= (~is_playing) ? 8'd127 : 8'd0;
                        display_val <= {7'd0, ~is_playing};
                        midi_trigger <= 1'b1;
                        
                    end else if (btnu_p) begin // BPM +1% (+8 MIDI steps)
                        bpm_val <= (bpm_val <= 7'd119) ? (bpm_val + 7'd8) : 7'd127;
                        midi_id <= 8'd31;
                        midi_val <= (bpm_val <= 7'd119) ? (bpm_val + 7'd8) : 7'd127;
                        display_val <= (bpm_val <= 7'd119) ? (bpm_val + 7'd8) : 7'd127;
                        midi_trigger <= 1'b1;
                        
                    end else if (btnd_p) begin // BPM -1% (-8 MIDI steps)
                        bpm_val <= (bpm_val >= 7'd8) ? (bpm_val - 7'd8) : 7'd0;
                        midi_id <= 8'd31;
                        midi_val <= (bpm_val >= 7'd8) ? (bpm_val - 7'd8) : 7'd0;
                        display_val <= (bpm_val >= 7'd8) ? (bpm_val - 7'd8) : 7'd0;
                        midi_trigger <= 1'b1;
                        
                    end else if (btnl_c && (pitch_bend_state == 2'b00)) begin // Key/Pitch Down Press (CC 32)
                        pitch_bend_state <= 2'b01;
                        next_key_offset = (key_offset > -8'sd12) ? (key_offset - 8'sd1) : -8'sd12;
                        key_offset <= next_key_offset;
                        midi_id <= 8'd32; midi_val <= 8'd127;
                        display_val <= abs_key(next_key_offset); midi_trigger <= 1'b1;
                        
                    end else if (!btnl_c && (pitch_bend_state == 2'b01)) begin // Key/Pitch Down Release (CC 32)
                        pitch_bend_state <= 2'b00;
                        midi_id <= 8'd32; midi_val <= 8'd0;
                        display_val <= abs_key(key_offset); midi_trigger <= 1'b1;
                        
                    end else if (btnr_c && (pitch_bend_state == 2'b00)) begin // Key/Pitch Up Press (CC 33)
                        pitch_bend_state <= 2'b10;
                        next_key_offset = (key_offset < 8'sd12) ? (key_offset + 8'sd1) : 8'sd12;
                        key_offset <= next_key_offset;
                        midi_id <= 8'd33; midi_val <= 8'd127;
                        display_val <= abs_key(next_key_offset); midi_trigger <= 1'b1;
                        
                    end else if (!btnr_c && (pitch_bend_state == 2'b10)) begin // Key/Pitch Up Release (CC 33)
                        pitch_bend_state <= 2'b00;
                        midi_id <= 8'd33; midi_val <= 8'd0;
                        display_val <= abs_key(key_offset); midi_trigger <= 1'b1;
                    end
                end
            endcase
        end
    end
endmodule
