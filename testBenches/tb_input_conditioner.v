`timescale 1ns / 1ps

// Testbench for the reset-enabled input_conditioner.v
// The DUT uses its real 1,000,000-clock debounce threshold.
// With a 100 MHz clock, one clock period is 10 ns.

module tb_input_conditioner;

    reg         clk;
    reg         reset;
    reg  [15:0] sw_raw;
    reg  [4:0]  btn_raw;

    wire [15:0] sw_clean;
    wire [15:0] sw_pulse;
    wire [4:0]  btn_clean;
    wire [4:0]  btn_pulse;

    integer switch_pulse_count;
    integer button_pulse_count;
    integer cycles;
    integer errors;

    localparam integer MAX_WAIT_CYCLES = 1_000_030;

    // Device under test (DUT)
    input_conditioner dut (
        .clk(clk),
        .reset(reset),
        .sw_raw(sw_raw),
        .btn_raw(btn_raw),
        .sw_clean(sw_clean),
        .sw_pulse(sw_pulse),
        .btn_clean(btn_clean),
        .btn_pulse(btn_pulse)
    );

    // 100 MHz clock: 10 ns period.
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Count output pulses so that one-cycle pulses are not missed.
    always @(posedge clk) begin
        if (sw_pulse[0])
            switch_pulse_count = switch_pulse_count + 1;

        if (btn_pulse[0])
            button_pulse_count = button_pulse_count + 1;
    end

    // Wait for switch 0 to reach the expected clean value.
    task wait_for_switch;
        input expected_value;
        input integer timeout_cycles;
        begin
            cycles = 0;
            while ((sw_clean[0] !== expected_value) &&
                   (cycles < timeout_cycles)) begin
                @(posedge clk);
                #1;
                cycles = cycles + 1;
            end
        end
    endtask

    // Wait for button 0 to reach the expected clean value.
    task wait_for_button;
        input expected_value;
        input integer timeout_cycles;
        begin
            cycles = 0;
            while ((btn_clean[0] !== expected_value) &&
                   (cycles < timeout_cycles)) begin
                @(posedge clk);
                #1;
                cycles = cycles + 1;
            end
        end
    endtask

    initial begin
        $display("==================================================");
        $display(" input_conditioner TESTBENCH");
        $display(" Clock: 100 MHz | Debounce threshold: 1,000,000");
        $display("==================================================");

        // Initialize all testbench signals.
        reset = 1'b1;
        sw_raw = 16'd0;
        btn_raw = 5'd0;
        switch_pulse_count = 0;
        button_pulse_count = 0;
        errors = 0;

        // TEST 1: Reset clears outputs.
        repeat (3) @(posedge clk);
        #1;
        if ((sw_clean === 16'd0) && (sw_pulse === 16'd0) &&
            (btn_clean === 5'd0) && (btn_pulse === 5'd0)) begin
            $display("PASS TEST 1: Reset clears all output signals.");
        end else begin
            $display("FAIL TEST 1: Outputs were not all zero during reset.");
            errors = errors + 1;
        end

        // Release reset away from the active clock edge.
        @(negedge clk);
        reset = 1'b0;
        repeat (5) @(posedge clk);
        #1;
        $display("INFO: Reset released.");

        // TEST 2: A short input glitch must not become a clean switch change.
        @(negedge clk);
        sw_raw[0] = 1'b1;
        repeat (5) @(negedge clk);
        sw_raw[0] = 1'b0;
        repeat (30) @(posedge clk);
        #1;
        if (sw_clean[0] === 1'b0) begin
            $display("PASS TEST 2: Short switch glitch was rejected.");
        end else begin
            $display("FAIL TEST 2: Short switch glitch changed sw_clean[0].");
            errors = errors + 1;
        end

        // TEST 3: A sustained switch change must be accepted after debounce.
        @(negedge clk);
        sw_raw[0] = 1'b1;
        wait_for_switch(1'b1, MAX_WAIT_CYCLES);
        if (sw_clean[0] === 1'b1) begin
            $display("PASS TEST 3: Switch became clean after debounce (%0d wait cycles).", cycles);
        end else begin
            $display("FAIL TEST 3: Switch did not become clean before timeout.");
            errors = errors + 1;
        end

        // Allow the registered pulse to be counted and verify exactly one pulse.
        repeat (5) @(posedge clk);
        #1;
        if (switch_pulse_count == 1) begin
            $display("PASS TEST 4: One switch-change pulse was generated.");
        end else begin
            $display("FAIL TEST 4: Expected 1 switch pulse, observed %0d.", switch_pulse_count);
            errors = errors + 1;
        end

        // TEST 5: A sustained button press must be accepted and create one pulse.
        @(negedge clk);
        btn_raw[0] = 1'b1;
        wait_for_button(1'b1, MAX_WAIT_CYCLES);
        if (btn_clean[0] === 1'b1) begin
            $display("PASS TEST 5: Button became clean after debounce (%0d wait cycles).", cycles);
        end else begin
            $display("FAIL TEST 5: Button did not become clean before timeout.");
            errors = errors + 1;
        end

        repeat (5) @(posedge clk);
        #1;
        if (button_pulse_count == 1) begin
            $display("PASS TEST 6: One button-press pulse was generated.");
        end else begin
            $display("FAIL TEST 6: Expected 1 button pulse, observed %0d.", button_pulse_count);
            errors = errors + 1;
        end

        // TEST 7: Releasing a button changes its clean level but must not
        // generate another press pulse.
        @(negedge clk);
        btn_raw[0] = 1'b0;
        wait_for_button(1'b0, MAX_WAIT_CYCLES);
        if (btn_clean[0] === 1'b0) begin
            $display("PASS TEST 7: Button release was debounced.");
        end else begin
            $display("FAIL TEST 7: Button did not return to clean zero.");
            errors = errors + 1;
        end

        repeat (5) @(posedge clk);
        #1;
        if (button_pulse_count == 1) begin
            $display("PASS TEST 8: Button release did not create a press pulse.");
        end else begin
            $display("FAIL TEST 8: Button pulse count changed on release (count=%0d).",
                     button_pulse_count);
            errors = errors + 1;
        end

        // TEST 9: Assert reset while signals are active. Reset is asynchronous,
        // so outputs should clear without waiting for another rising clock edge.
        @(negedge clk);
        reset = 1'b1;
        #1;
        if ((sw_clean === 16'd0) && (sw_pulse === 16'd0) &&
            (btn_clean === 5'd0) && (btn_pulse === 5'd0)) begin
            $display("PASS TEST 9: Asserting reset immediately clears outputs.");
        end else begin
            $display("FAIL TEST 9: Outputs did not clear immediately on reset.");
            errors = errors + 1;
        end

        // Keep raw inputs low while reset is active, then release reset.
        sw_raw = 16'd0;
        btn_raw = 5'd0;
        repeat (2) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;
        repeat (10) @(posedge clk);
        #1;

        if ((sw_clean === 16'd0) && (btn_clean === 5'd0)) begin
            $display("PASS TEST 10: Design resumes from a cleared state after reset.");
        end else begin
            $display("FAIL TEST 10: Outputs were not zero after reset release.");
            errors = errors + 1;
        end

        $display("--------------------------------------------------");
        if (errors == 0) begin
            $display("ALL TESTS PASSED.");
        end else begin
            $display("TESTBENCH FINISHED WITH %0d FAILURE(S).", errors);
        end
        $display("--------------------------------------------------");

        $finish;
    end

    // Safety timeout in case the testbench gets stuck.
    initial begin
        #60_000_000;
        $display("FAIL: Global simulation timeout.");
        $finish;
    end

endmodule
