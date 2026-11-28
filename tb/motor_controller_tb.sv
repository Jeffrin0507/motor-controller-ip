
`timescale 1ns/1ps

module motor_controller_tb;

    // Clock and reset
    reg clk;
    reg rst_n;

    // Configuration inputs
    reg pwm_en;
    reg load;
    reg motor_type;

    reg [7:0] duty_in;
    reg [7:0] prescale_in;

    reg dir;
    reg fault_clr;

    reg soft_start_en;
    reg dual_edge_en;

    reg [3:0] deadband_cfg;
    reg [7:0] wdog_timeout;

    // Fault inputs
    reg overcurrent;
    reg overvoltage;
    reg overtemp;
    reg motor_stall;
    reg wdog_kick;

    // Feedback inputs
    reg [7:0] speed_feedback;

    // Hall sensors
    reg hall_u;
    reg hall_v;
    reg hall_w;

    // Outputs
    wire pwm_u_h;
    wire pwm_u_l;

    wire pwm_v_h;
    wire pwm_v_l;

    wire pwm_w_h;
    wire pwm_w_l;

    wire fault_out;
    wire wdog_fault;
    wire overtemp_out;
    wire stall_out;

    wire [7:0] count_out;
    wire [7:0] speed_out;
    wire [7:0] status_out;

    integer i;
    integer pwm_transitions;

    // DUT: Device Under Test
    pwm_controller_adv DUT (
        .clk(clk),
        .rst_n(rst_n),

        .pwm_en(pwm_en),
        .load(load),

        .motor_type(motor_type),
        .duty_in(duty_in),
        .prescale_in(prescale_in),

        .dir(dir),
        .fault_clr(fault_clr),

        .soft_start_en(soft_start_en),
        .dual_edge_en(dual_edge_en),

        .deadband_cfg(deadband_cfg),
        .wdog_timeout(wdog_timeout),

        .overcurrent(overcurrent),
        .overvoltage(overvoltage),
        .overtemp(overtemp),
        .motor_stall(motor_stall),
        .wdog_kick(wdog_kick),

        .speed_feedback(speed_feedback),

        .hall_u(hall_u),
        .hall_v(hall_v),
        .hall_w(hall_w),

        .pwm_u_h(pwm_u_h),
        .pwm_u_l(pwm_u_l),

        .pwm_v_h(pwm_v_h),
        .pwm_v_l(pwm_v_l),

        .pwm_w_h(pwm_w_h),
        .pwm_w_l(pwm_w_l),

        .fault_out(fault_out),
        .wdog_fault(wdog_fault),
        .overtemp_out(overtemp_out),
        .stall_out(stall_out),

        .count_out(count_out),
        .speed_out(speed_out),
        .status_out(status_out)
    );

    // Clock: 10 ns period
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Waveform monitoring
    initial begin
        $dumpfile("motor_controller.vcd");
        $dumpvars(0, motor_controller_tb);
    end

    // Basic shoot-through monitor
    always @(negedge clk) begin
        if (rst_n) begin
            if (pwm_u_h && pwm_u_l) begin
                $display("ERROR: U phase shoot-through at %0t", $time);
                $finish;
            end

            if (pwm_v_h && pwm_v_l) begin
                $display("ERROR: V phase shoot-through at %0t", $time);
                $finish;
            end

            if (pwm_w_h && pwm_w_l) begin
                $display("ERROR: W phase shoot-through at %0t", $time);
                $finish;
            end
        end
    end

    // Wait for a specified number of clock cycles
    task wait_cycles;
        input integer cycles;
        integer j;
        begin
            for (j = 0; j < cycles; j = j + 1)
                @(posedge clk);
            #1;
        end
    endtask

    // Check all outputs are OFF
    task check_all_off;
        begin
            if ({pwm_u_h,pwm_u_l,
                 pwm_v_h,pwm_v_l,
                 pwm_w_h,pwm_w_l} !== 6'b000000) begin

                $display("ERROR: Outputs not OFF at %0t", $time);
                $finish;
            end
        end
    endtask

    // Test sequence
    initial begin

        $display("------------------------------------");
        $display(" MOTOR CONTROLLER IP TESTBENCH");
        $display("------------------------------------");

        // Initialize inputs
        rst_n = 0;
        pwm_en = 0;
        load = 0;

        motor_type = 1'b1;

        duty_in = 8'd80;
        prescale_in = 8'd0;

        dir = 0;
        fault_clr = 0;

        soft_start_en = 1;
        dual_edge_en = 1;

        deadband_cfg = 4'd2;
        wdog_timeout = 8'd0;

        overcurrent = 0;
        overvoltage = 0;
        overtemp = 0;
        motor_stall = 0;
        wdog_kick = 0;

        speed_feedback = 8'd0;

        hall_u = 1;
        hall_v = 0;
        hall_w = 1;

        // ------------------------------------------------
        // TEST 1: RESET
        // ------------------------------------------------

        $display("\nTEST 1: Reset");

        wait_cycles(4);

        rst_n = 1;
        wait_cycles(3);

        if (count_out !== 8'd0) begin
            $display("ERROR: Counter reset failed");
            $finish;
        end

        $display("PASS: Reset completed");

        // ------------------------------------------------
        // TEST 2: PWM ENABLE AND SOFT START
        // ------------------------------------------------

        $display("\nTEST 2: PWM and Soft Start");

        pwm_en = 1;

        load = 1;
        @(posedge clk);
        #1;
        load = 0;

        wait_cycles(30);

        if (count_out == 8'd0) begin
            $display("ERROR: PWM counter is not running");
            $finish;
        end

        if (status_out[3] !== 1'b0) begin
            // Soft start should still be progressing
            $display("INFO: Soft start is progressing");
        end

        wait_cycles(300);

        if (status_out[3] !== 1'b1) begin
            $display("ERROR: Soft start did not complete");
            $finish;
        end

        $display("PASS: PWM counter and soft start");

        // ------------------------------------------------
        // TEST 3: PWM ACTIVITY
        // ------------------------------------------------

        $display("\nTEST 3: PWM Output Activity");

        pwm_transitions = 0;

        for (i = 0; i < 600; i = i + 1) begin
            @(posedge clk);
            #1;

            if (pwm_u_h || pwm_u_l ||
                pwm_v_h || pwm_v_l ||
                pwm_w_h || pwm_w_l)
                pwm_transitions = pwm_transitions + 1;
        end

        if (pwm_transitions == 0) begin
            $display("ERROR: No PWM output activity");
            $finish;
        end

        $display("PASS: PWM output activity detected");

        // ------------------------------------------------
        // TEST 4: BLDC COMMUTATION
        // ------------------------------------------------

        $display("\nTEST 4: BLDC Hall Commutation");

        motor_type = 1'b1;
        dir = 0;

        // Hall state 101: U high, V low
        hall_u = 1; hall_v = 0; hall_w = 1;
        wait_cycles(12);

        if (pwm_v_l !== 1'b1) begin
            $display("ERROR: Hall 101 commutation failed");
            $finish;
        end

        // Hall state 100: U high, W low
        hall_u = 1; hall_v = 0; hall_w = 0;
        wait_cycles(12);

        if (pwm_w_l !== 1'b1) begin
            $display("ERROR: Hall 100 commutation failed");
            $finish;
        end

        // Hall state 110: V high, W low
        hall_u = 1; hall_v = 1; hall_w = 0;
        wait_cycles(12);

        if (pwm_w_l !== 1'b1) begin
            $display("ERROR: Hall 110 commutation failed");
            $finish;
        end

        // Hall state 010: V high, U low
        hall_u = 0; hall_v = 1; hall_w = 0;
        wait_cycles(12);

        if (pwm_u_l !== 1'b1) begin
            $display("ERROR: Hall 010 commutation failed");
            $finish;
        end

        // Hall state 011: W high, U low
        hall_u = 0; hall_v = 1; hall_w = 1;
        wait_cycles(12);

        if (pwm_u_l !== 1'b1) begin
            $display("ERROR: Hall 011 commutation failed");
            $finish;
        end

        // Hall state 001: W high, V low
        hall_u = 0; hall_v = 0; hall_w = 1;
        wait_cycles(12);

        if (pwm_v_l !== 1'b1) begin
            $display("ERROR: Hall 001 commutation failed");
            $finish;
        end

        $display("PASS: Six valid Hall states");

        // ------------------------------------------------
        // TEST 5: INVALID HALL STATE
        // ------------------------------------------------

        $display("\nTEST 5: Invalid Hall State");

        hall_u = 0;
        hall_v = 0;
        hall_w = 0;

        wait_cycles(12);

        check_all_off();

        $display("PASS: Invalid Hall state");

        // ------------------------------------------------
        // TEST 6: OVERCURRENT PROTECTION
        // ------------------------------------------------

        $display("\nTEST 6: Overcurrent Protection");

        hall_u = 1;
        hall_v = 0;
        hall_w = 1;

        wait_cycles(12);

        overcurrent = 1;
        #1;

        check_all_off();

        wait_cycles(2);

        if (fault_out !== 1'b1) begin
            $display("ERROR: Overcurrent fault not latched");
            $finish;
        end

        $display("PASS: Overcurrent shutdown");

        // Clear fault
        overcurrent = 0;
        fault_clr = 1;

        wait_cycles(2);

        fault_clr = 0;

        wait_cycles(3);

        if (fault_out !== 1'b0) begin
            $display("ERROR: Fault clear failed");
            $finish;
        end

        $display("PASS: Fault clear");

        // ------------------------------------------------
        // TEST 7: OVERVOLTAGE PROTECTION
        // ------------------------------------------------

        $display("\nTEST 7: Overvoltage Protection");

        overvoltage = 1;
        #1;

        check_all_off();

        wait_cycles(2);

        if (fault_out !== 1'b1) begin
            $display("ERROR: Overvoltage not detected");
            $finish;
        end

        overvoltage = 0;
        fault_clr = 1;

        wait_cycles(2);
        fault_clr = 0;

        $display("PASS: Overvoltage protection");

        // ------------------------------------------------
        // TEST 8: OVERTEMPERATURE
        // ------------------------------------------------

        $display("\nTEST 8: Overtemperature Detection");

        overtemp = 1;
        wait_cycles(2);

        if (overtemp_out !== 1'b1) begin
            $display("ERROR: Overtemperature not detected");
            $finish;
        end

        overtemp = 0;
        fault_clr = 1;

        wait_cycles(2);
        fault_clr = 0;

        $display("PASS: Overtemperature detection");

        // ------------------------------------------------
        // TEST 9: MOTOR STALL
        // ------------------------------------------------

        $display("\nTEST 9: Motor Stall Detection");

        motor_stall = 1;
        wait_cycles(2);

        if (stall_out !== 1'b1) begin
            $display("ERROR: Motor stall not detected");
            $finish;
        end

        motor_stall = 0;
        fault_clr = 1;

        wait_cycles(2);
        fault_clr = 0;

        $display("PASS: Motor stall detection");

        // ------------------------------------------------
        // TEST 10: WATCHDOG TIMEOUT
        // ------------------------------------------------

        $display("\nTEST 10: Watchdog Timeout");

        wdog_timeout = 8'd8;

        load = 1;
        @(posedge clk);
        #1;
        load = 0;

        wait_cycles(15);

        if (wdog_fault !== 1'b1) begin
            $display("ERROR: Watchdog timeout not detected");
            $finish;
        end

        $display("PASS: Watchdog timeout");

        // Clear watchdog
        fault_clr = 1;
        wait_cycles(2);
        fault_clr = 0;

        wdog_timeout = 8'd0;

        load = 1;
        @(posedge clk);
        #1;
        load = 0;

        wait_cycles(3);

        // ------------------------------------------------
        // TEST 11: SPEED FEEDBACK
        // ------------------------------------------------

        $display("\nTEST 11: Speed Feedback");

        speed_feedback = 8'd120;

        wait_cycles(2);

        if (speed_out !== 8'd120) begin
            $display("ERROR: Speed feedback failed");
            $finish;
        end

        $display("PASS: Speed feedback");

        // ------------------------------------------------
        // FINAL RESULT
        // ------------------------------------------------

        pwm_en = 0;
        wait_cycles(5);

        check_all_off();

        $display("\n------------------------------------");
        $display(" ALL TESTS PASSED");
        $display("------------------------------------");

        $finish;

    end

endmodule
