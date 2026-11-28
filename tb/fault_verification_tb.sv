
`timescale 1ns/1ps

module fault_verification_tb;

    reg clk, rst_n;
    reg pwm_en, load, motor_type;
    reg [7:0] duty_in, prescale_in;
    reg dir, fault_clr, soft_start_en, dual_edge_en;
    reg [3:0] deadband_cfg;
    reg [7:0] wdog_timeout;
    reg overcurrent, overvoltage, overtemp, motor_stall, wdog_kick;
    reg [7:0] speed_feedback;
    reg hall_u, hall_v, hall_w;

    wire pwm_u_h, pwm_u_l;
    wire pwm_v_h, pwm_v_l;
    wire pwm_w_h, pwm_w_l;
    wire fault_out, wdog_fault, overtemp_out, stall_out;
    wire [7:0] count_out, speed_out, status_out;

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

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task check_all_off;
        begin
            if ({pwm_u_h,pwm_u_l,
                 pwm_v_h,pwm_v_l,
                 pwm_w_h,pwm_w_l} !== 6'b000000)
                $fatal(1, "FAIL: PWM outputs not all OFF");
        end
    endtask

    initial begin
        $dumpfile("fault_verification.vcd");
        $dumpvars(0, fault_verification_tb);

        rst_n = 0;
        pwm_en = 0;
        load = 0;
        motor_type = 0;
        duty_in = 128;
        prescale_in = 0;
        dir = 0;
        fault_clr = 0;
        soft_start_en = 0;
        dual_edge_en = 1;
        deadband_cfg = 2;
        wdog_timeout = 0;
        overcurrent = 0;
        overvoltage = 0;
        overtemp = 0;
        motor_stall = 0;
        wdog_kick = 0;
        speed_feedback = 0;
        hall_u = 1;
        hall_v = 0;
        hall_w = 1;

        repeat (4) @(negedge clk);
        rst_n = 1;

        // Configure controller
        pwm_en = 1;
        load = 1;
        @(negedge clk);
        load = 0;

        // Allow PWM to become active
        repeat (300) @(posedge clk);
        #1;

        if (!({pwm_u_h,pwm_u_l,
               pwm_v_h,pwm_v_l,
               pwm_w_h,pwm_w_l} !== 6'b000000))
            $fatal(1, "FAIL: No PWM activity before fault");

        $display("PASS: Controller active before fault");

        // TEST 1: Assert overcurrent
        @(negedge clk);
        overcurrent = 1;
        #1;

        // Check immediate PWM shutdown
        check_all_off();

        $display("PWM outputs immediately shut down");

        // Check fault output after the next rising edge
        @(posedge clk);
        #1;

        $display("fault_out = %b", fault_out);

        if (fault_out !== 1'b1)
            $fatal(1, "FAIL: Fault output not asserted");

        $display("PASS: Overcurrent fault indication");
        $display("PASS: Immediate overcurrent shutdown");

        // TEST 2: Fault must remain latched
        repeat (3) @(posedge clk);
        @(negedge clk);
        overcurrent = 0;
        #1;

        check_all_off();

        if (fault_out !== 1'b1)
            $fatal(1, "FAIL: Fault did not remain latched");

        $display("PASS: Fault remains latched");

        // TEST 3: Clear while fault is still active
        @(negedge clk);
        overcurrent = 1;
        fault_clr = 1;

        repeat (2) @(posedge clk);
        @(negedge clk);
        fault_clr = 0;
        #1;

        if (fault_out !== 1'b1)
            $fatal(1, "FAIL: Active fault was incorrectly cleared");

        $display("PASS: Active fault has priority over clear");

        // Remove fault and clear latch
        @(negedge clk);
        overcurrent = 0;
        fault_clr = 1;

        @(posedge clk);
        #1;

        fault_clr = 0;

        if (fault_out !== 1'b0)
            $fatal(1, "FAIL: Fault did not clear");

        $display("PASS: Fault cleared after input deassertion");

        // Allow outputs to recover
        repeat (10) @(posedge clk);

        $display("PASS: Fault verification completed");

        $finish;
    end

endmodule

