module top_fpga_dj (
    input  wire        CLK100MHZ,
    input  wire        CPU_RESETN,   // Active-low onboard reset button
    input  wire [15:0] SW,
    input  wire        BTNC, BTNU, BTND, BTNL, BTNR,
    output wire        UART_RXD_OUT, // FPGA Pin D4 -> USB FTDI RX
    output wire [7:0]  AN,
    output wire [6:0]  SEG
);
    wire sys_reset = ~CPU_RESETN;

    wire [15:0] sw_clean, sw_pulse;
    wire [4:0]  btn_clean, btn_pulse;

    wire        midi_trigger, fsm_busy;
    wire [7:0]  midi_id, midi_val, display_val;
    wire [1:0]  current_mode;

    wire [7:0]  tx_byte;
    wire        tx_start, tx_busy;

    input_conditioner u_cond (
        .clk(CLK100MHZ),
        .sw_raw(SW),
        .btn_raw({BTNC, BTNU, BTND, BTNL, BTNR}),
        .sw_clean(sw_clean),
        .sw_pulse(sw_pulse),
        .btn_clean(btn_clean),
        .btn_pulse(btn_pulse)
    );

    dj_state_controller u_ctrl (
        .clk(CLK100MHZ),
        .fsm_busy(fsm_busy),
        .sw_clean(sw_clean),
        .sw_pulse(sw_pulse),
        .btn_clean(btn_clean),
        .btn_pulse(btn_pulse),
        .midi_trigger(midi_trigger),
        .midi_id(midi_id),
        .midi_val(midi_val),
        .current_mode(current_mode),
        .display_val(display_val)
    );

    midi_fsm u_fsm (
        .clk(CLK100MHZ),
        .reset(sys_reset),
        .trigger(midi_trigger),
        .control_id(midi_id),
        .control_val(midi_val),
        .tx_busy(tx_busy),
        .tx_byte(tx_byte),
        .tx_start(tx_start),
        .fsm_busy(fsm_busy)
    );

    uart_tx u_uart (
        .clk(CLK100MHZ),
        .reset(sys_reset),
        .tx_start(tx_start),
        .tx_byte(tx_byte),
        .tx_serial(UART_RXD_OUT),
        .tx_busy(tx_busy)
    );

    seven_seg_controller u_disp (
        .clk(CLK100MHZ),
        .mode(current_mode),
        .value(display_val),
        .an(AN),
        .seg(SEG)
    );
endmodule