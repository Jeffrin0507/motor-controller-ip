// ================================================================
// MODULE 5: TOP-LEVEL MOTOR CONTROLLER IP
// ================================================================
module pwm_controller_adv (

    input wire clk,
    input wire rst_n,

    input wire pwm_en,
    input wire load,

    input wire motor_type,
    input wire [7:0] duty_in,
    input wire [7:0] prescale_in,

    input wire dir,
    input wire fault_clr,

    input wire soft_start_en,
    input wire dual_edge_en,

    input wire [3:0] deadband_cfg,
    input wire [7:0] wdog_timeout,

    input wire overcurrent,
    input wire overvoltage,
    input wire overtemp,
    input wire motor_stall,
    input wire wdog_kick,

    input wire [7:0] speed_feedback,

    input wire hall_u,
    input wire hall_v,
    input wire hall_w,

    output wire pwm_u_h,
    output wire pwm_u_l,

    output wire pwm_v_h,
    output wire pwm_v_l,

    output wire pwm_w_h,
    output wire pwm_w_l,

    output wire fault_out,
    output wire wdog_fault,
    output wire overtemp_out,
    output wire stall_out,

    output wire [7:0] count_out,
    output wire [7:0] speed_out,
    output wire [7:0] status_out
);

    wire w_any_fault;
    wire w_pwm_raw;
    wire w_soft_done;
    wire w_count_dir;

    wire req_u_h, req_u_l;
    wire req_v_h, req_v_l;
    wire req_w_h, req_w_l;

    wire u_h_int, u_l_int;
    wire v_h_int, v_l_int;
    wire w_h_int, w_l_int;

    reg [7:0] speed_reg;

    // ------------------------------------------------------------
    // 1. FAULT MONITOR
    // ------------------------------------------------------------
    fault_monitor u_fault_monitor (
        .clk(clk),
        .rst_n(rst_n),
        .fault_clr(fault_clr),
        .pwm_en(pwm_en),
        .load(load),

        .overcurrent(overcurrent),
        .overvoltage(overvoltage),
        .overtemp(overtemp),
        .motor_stall(motor_stall),

        .wdog_timeout(wdog_timeout),
        .wdog_kick(wdog_kick),

        .fault_out(fault_out),
        .wdog_fault(wdog_fault),
        .overtemp_out(overtemp_out),
        .stall_out(stall_out),
        .any_fault(w_any_fault)
    );

    // ------------------------------------------------------------
    // 2. PWM TIMEBASE
    // ------------------------------------------------------------
    pwm_timebase u_pwm_timebase (
        .clk(clk),
        .rst_n(rst_n),
        .pwm_en(pwm_en),
        .load(load),
        .any_fault(w_any_fault),

        .prescale_in(prescale_in),
        .duty_in(duty_in),

        .soft_start_en(soft_start_en),
        .dual_edge_en(dual_edge_en),

        .pwm_raw(w_pwm_raw),
        .count_out(count_out),
        .soft_done_out(w_soft_done),
        .count_dir_out(w_count_dir)
    );

    // ------------------------------------------------------------
    // 3. MOTOR COMMUTATION
    // ------------------------------------------------------------
    motor_commutation u_motor_commutation (
        .pwm_en(pwm_en),
        .any_fault(w_any_fault),

        .motor_type(motor_type),
        .dir(dir),
        .pwm_raw(w_pwm_raw),

        .hall_u(hall_u),
        .hall_v(hall_v),
        .hall_w(hall_w),

        .req_u_h(req_u_h),
        .req_u_l(req_u_l),

        .req_v_h(req_v_h),
        .req_v_l(req_v_l),

        .req_w_h(req_w_h),
        .req_w_l(req_w_l)
    );

    // ------------------------------------------------------------
    // 4. U PHASE DEAD-TIME CONTROL
    // ------------------------------------------------------------
    deadband_gen u_deadband_u (
        .clk(clk),
        .rst_n(rst_n),
        .load(load),
        .pwm_en(pwm_en),
        .any_fault(w_any_fault),

        .deadband_cfg(deadband_cfg),

        .req_h(req_u_h),
        .req_l(req_u_l),

        .pwm_h(u_h_int),
        .pwm_l(u_l_int)
    );

    // ------------------------------------------------------------
    // 5. V PHASE DEAD-TIME CONTROL
    // ------------------------------------------------------------
    deadband_gen u_deadband_v (
        .clk(clk),
        .rst_n(rst_n),
        .load(load),
        .pwm_en(pwm_en),
        .any_fault(w_any_fault),

        .deadband_cfg(deadband_cfg),

        .req_h(req_v_h),
        .req_l(req_v_l),

        .pwm_h(v_h_int),
        .pwm_l(v_l_int)
    );

    // ------------------------------------------------------------
    // 6. W PHASE DEAD-TIME CONTROL
    // ------------------------------------------------------------
    deadband_gen u_deadband_w (
        .clk(clk),
        .rst_n(rst_n),
        .load(load),
        .pwm_en(pwm_en),
        .any_fault(w_any_fault),

        .deadband_cfg(deadband_cfg),

        .req_h(req_w_h),
        .req_l(req_w_l),

        .pwm_h(w_h_int),
        .pwm_l(w_l_int)
    );

    // ------------------------------------------------------------
    // 7. FINAL HARDWARE FAULT GATING
    // ------------------------------------------------------------
    assign pwm_u_h = u_h_int & pwm_en & ~w_any_fault;
    assign pwm_u_l = u_l_int & pwm_en & ~w_any_fault;

    assign pwm_v_h = v_h_int & pwm_en & ~w_any_fault;
    assign pwm_v_l = v_l_int & pwm_en & ~w_any_fault;

    assign pwm_w_h = w_h_int & pwm_en & ~w_any_fault;
    assign pwm_w_l = w_l_int & pwm_en & ~w_any_fault;

    // ------------------------------------------------------------
    // 8. SPEED FEEDBACK REGISTER
    // ------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n)
            speed_reg <= 8'd0;
        else
            speed_reg <= speed_feedback;
    end

    assign speed_out = speed_reg;

    // ------------------------------------------------------------
    // 9. STATUS REGISTER MAPPING
    // ------------------------------------------------------------
    assign status_out = {
        w_any_fault,
        w_count_dir,
        overtemp_out,
        stall_out,
        w_soft_done,
        wdog_fault,
        fault_out,
        pwm_en
    };

endmodule
