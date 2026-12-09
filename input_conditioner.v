module input_conditioner (
    input  wire        clk,          // 100 MHz system clock
    input  wire        reset,        // Active-high system reset
    input  wire [15:0] sw_raw,       // Raw switches SW[15:0]
    input  wire [4:0]  btn_raw,      // {BTNC, BTNU, BTND, BTNL, BTNR}
    output reg  [15:0] sw_clean,     // Debounced switch levels
    output reg  [15:0] sw_pulse,     // 1-cycle pulse whenever a switch flips
    output reg  [4:0]  btn_clean,    // Debounced button levels
    output reg  [4:0]  btn_pulse     // 1-cycle rising-edge pulse on button press
);
    // 10 ms at 100 MHz = 1,000,000 clock cycles.
    localparam DEBOUNCE_MAX = 20'd1_000_000;

    wire [20:0] raw_all = {btn_raw, sw_raw};
    reg  [20:0] sync_0, sync_1, stable_state, prev_stable;
    reg  [19:0] cnt [20:0];

    integer i;

    // The active-high reset is shared with the other system modules.
    // It clears synchronizers, debounce history, counters, and output pulses.
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            sync_0      <= 21'd0;
            sync_1      <= 21'd0;
            stable_state <= 21'd0;
            prev_stable <= 21'd0;

            sw_clean    <= 16'd0;
            sw_pulse    <= 16'd0;
            btn_clean   <= 5'd0;
            btn_pulse   <= 5'd0;

            for (i = 0; i < 21; i = i + 1) begin
                cnt[i] <= 20'd0;
            end
        end else begin
            // Two-stage synchronizer for asynchronous physical inputs.
            sync_0 <= raw_all;
            sync_1 <= sync_0;

            // Save the previous accepted input state for edge detection.
            prev_stable <= stable_state;

            // Each of the 21 inputs has its own debounce counter.
            for (i = 0; i < 21; i = i + 1) begin
                if (sync_1[i] == stable_state[i]) begin
                    cnt[i] <= 20'd0;
                end else begin
                    cnt[i] <= cnt[i] + 20'd1;
                    if (cnt[i] >= DEBOUNCE_MAX) begin
                        stable_state[i] <= sync_1[i];
                        cnt[i] <= 20'd0;
                    end
                end
            end

            // Publish the debounced levels.
            sw_clean  <= stable_state[15:0];
            btn_clean <= stable_state[20:16];

            // Switches pulse on either transition; buttons pulse on press only.
            sw_pulse  <= stable_state[15:0] ^ prev_stable[15:0];
            btn_pulse <= stable_state[20:16] & ~prev_stable[20:16];
        end
    end
endmodule
