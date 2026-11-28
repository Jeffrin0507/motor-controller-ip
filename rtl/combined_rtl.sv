
 // ================================================================
 // MOTOR CONTROLLER IP CORE
 // Verilog-2001
 // ================================================================

 // ================================================================
 // MODULE 1: FAULT MONITOR AND WATCHDOG
 // ================================================================
module fault_monitor (
    input wire clk,
    input wire rst_n,
    input wire fault_clr,
    input wire pwm_en,
    input wire load,

    input wire overcurrent,
    input wire overvoltage,
    input wire overtemp,
    input wire motor_stall,

    input wire [7:0] wdog_timeout,
    input wire wdog_kick,

    output wire fault_out,
    output wire wdog_fault,
    output wire overtemp_out,
    output wire stall_out,
    output wire any_fault
);

    reg fault_latch;
    reg overtemp_latch;
    reg stall_latch;
    reg wdog_fault_latch;

    reg [7:0] wdog_reg;
    reg [7:0] wdog_cnt;

    // Hardware fault latches
    always @(posedge clk) begin
        if (!rst_n) begin
            fault_latch    <= 1'b0;
            overtemp_latch <= 1'b0;
            stall_latch    <= 1'b0;
        end
        else begin

            // Overcurrent / overvoltage latch
            if (overcurrent || overvoltage)
                fault_latch <= 1'b1;
            else if (fault_clr)
                fault_latch <= 1'b0;

            // Overtemperature latch
            if (overtemp)
                overtemp_latch <= 1'b1;
            else if (fault_clr)
                overtemp_latch <= 1'b0;

            // Motor stall latch
            if (motor_stall)
                stall_latch <= 1'b1;
            else if (fault_clr)
                stall_latch <= 1'b0;
        end
    end

    // Watchdog configuration
    always @(posedge clk) begin
        if (!rst_n)
            wdog_reg <= 8'd0;
        else if (load)
            wdog_reg <= wdog_timeout;
    end

    // Watchdog counter
    always @(posedge clk) begin
        if (!rst_n || fault_clr) begin
            wdog_cnt         <= 8'd0;
            wdog_fault_latch <= 1'b0;
        end
        else if (!pwm_en || wdog_kick) begin
            wdog_cnt <= 8'd0;
        end
        else if (wdog_reg != 8'd0) begin
            if (wdog_cnt >= (wdog_reg - 8'd1)) begin
                wdog_fault_latch <= 1'b1;
            end
            else begin
                wdog_cnt <= wdog_cnt + 8'd1;
            end
        end
    end

    assign fault_out    = fault_latch;
    assign wdog_fault   = wdog_fault_latch;
    assign overtemp_out = overtemp_latch;
    assign stall_out    = stall_latch;

    assign any_fault =
        fault_latch |
        overcurrent |
        overvoltage |
        overtemp_latch |
        overtemp |
        stall_latch |
        motor_stall |
        wdog_fault_latch;

endmodule


// ================================================================
// MODULE 2: PWM TIMEBASE AND SOFT START
// ================================================================
module pwm_timebase (
    input wire clk,
    input wire rst_n,
    input wire pwm_en,
    input wire load,
    input wire any_fault,

    input wire [7:0] prescale_in,
    input wire [7:0] duty_in,

    input wire soft_start_en,
    input wire dual_edge_en,

    output wire pwm_raw,
    output wire [7:0] count_out,
    output wire soft_done_out,
    output wire count_dir_out
);

    reg [7:0] prescale_reg;
    reg [7:0] prescale_cnt;

    reg [7:0] duty_reg;
    reg [7:0] duty_actual;
    reg [7:0] soft_cnt;

    reg [7:0] counter;

    reg soft_done;
    reg count_dir;

    wire clk_en;

    // Prescaler
    always @(posedge clk) begin
        if (!rst_n)
            prescale_reg <= 8'd0;
        else if (load)
            prescale_reg <= prescale_in;
    end

    always @(posedge clk) begin
        if (!rst_n || !pwm_en || any_fault)
            prescale_cnt <= 8'd0;
        else if (clk_en)
            prescale_cnt <= 8'd0;
        else
            prescale_cnt <= prescale_cnt + 8'd1;
    end

    assign clk_en = (prescale_cnt >= prescale_reg);

    // Duty configuration and soft-start
    always @(posedge clk) begin
        if (!rst_n) begin
            duty_reg    <= 8'd0;
            duty_actual <= 8'd0;
            soft_cnt    <= 8'd0;
            soft_done   <= 1'b0;
        end
        else if (!pwm_en || any_fault) begin
            duty_actual <= 8'd0;
            soft_cnt    <= 8'd0;
            soft_done   <= 1'b0;
        end
        else if (load) begin
            duty_reg <= duty_in;
            soft_cnt <= 8'd0;

            if (soft_start_en) begin
                duty_actual <= 8'd0;
                soft_done <= (duty_in == 8'd0);
            end
            else begin
                duty_actual <= duty_in;
                soft_done <= 1'b1;
            end
        end
        else if (!soft_start_en) begin
            duty_actual <= duty_reg;
            soft_done <= 1'b1;
        end
        else if (clk_en && !soft_done) begin
            if (soft_cnt < duty_reg) begin
                soft_cnt <= soft_cnt + 8'd1;
                duty_actual <= soft_cnt + 8'd1;
            end
            else begin
                soft_done <= 1'b1;
            end
        end
        else if (soft_done) begin
            duty_actual <= duty_reg;
        end
    end

    // PWM counter
    always @(posedge clk) begin
        if (!rst_n || !pwm_en || any_fault) begin
            counter   <= 8'd0;
            count_dir <= 1'b0;
        end
        else if (clk_en) begin
            if (!dual_edge_en) begin
                counter <= counter + 8'd1;
                count_dir <= 1'b0;
            end
            else begin
                if (!count_dir) begin
                    if (counter == 8'd255) begin
                        count_dir <= 1'b1;
                        counter <= 8'd254;
                    end
                    else begin
                        counter <= counter + 8'd1;
                    end
                end
                else begin
                    if (counter == 8'd0) begin
                        count_dir <= 1'b0;
                        counter <= 8'd1;
                    end
                    else begin
                        counter <= counter - 8'd1;
                    end
                end
            end
        end
    end

    // Center-aligned PWM pulse around counter peak
    assign pwm_raw =
        (duty_actual != 8'd0) &&
        (counter >= (8'd255 - duty_actual));

    assign count_out = counter;
    assign count_dir_out = count_dir;
    assign soft_done_out = soft_done;

endmodule


// ================================================================
// MODULE 3: DEAD-TIME GENERATOR
// One instance per inverter leg
// ================================================================
module deadband_gen (
    input wire clk,
    input wire rst_n,
    input wire load,
    input wire pwm_en,
    input wire any_fault,

    input wire [3:0] deadband_cfg,

    input wire req_h,
    input wire req_l,

    output reg pwm_h,
    output reg pwm_l
);

    reg [3:0] deadband_reg;
    reg [3:0] dead_cnt;

    reg req_h_d;
    reg req_l_d;

    always @(posedge clk) begin
        if (!rst_n)
            deadband_reg <= 4'd3;
        else if (load)
            deadband_reg <= deadband_cfg;
    end

    always @(posedge clk) begin
        if (!rst_n || !pwm_en || any_fault) begin
            pwm_h   <= 1'b0;
            pwm_l   <= 1'b0;
            dead_cnt <= 4'd0;
            req_h_d <= 1'b0;
            req_l_d <= 1'b0;
        end
        else if (req_h && req_l) begin
            // Illegal request: force both outputs OFF
            pwm_h <= 1'b0;
            pwm_l <= 1'b0;
            dead_cnt <= deadband_reg;
            req_h_d <= req_h;
            req_l_d <= req_l;
        end
        else if ((req_h != req_h_d) ||
                 (req_l != req_l_d)) begin

            // Switching transition: both outputs OFF
            pwm_h <= 1'b0;
            pwm_l <= 1'b0;

            // Compensate for the transition-detection clock
            if (deadband_reg != 4'd0)
                dead_cnt <= deadband_reg - 4'd1;
            else
                dead_cnt <= 4'd0;
            req_h_d <= req_h;
            req_l_d <= req_l;
        end

        else if (dead_cnt != 4'd0) begin
            pwm_h <= 1'b0;
            pwm_l <= 1'b0;

            dead_cnt <= dead_cnt - 4'd1;
        end
        else begin
            // Mutually exclusive output activation
            pwm_h <= req_h;
            pwm_l <= req_l;
        end
    end

endmodule


// ================================================================
// MODULE 4: MOTOR COMMUTATION
// ================================================================
module motor_commutation (
    input wire pwm_en,
    input wire any_fault,

    input wire motor_type,
    input wire dir,

    input wire pwm_raw,

    input wire hall_u,
    input wire hall_v,
    input wire hall_w,

    output reg req_u_h,
    output reg req_u_l,

    output reg req_v_h,
    output reg req_v_l,

    output reg req_w_h,
    output reg req_w_l
);

    wire [2:0] hall_state;
    wire [2:0] active_hall;

    assign hall_state = {hall_u, hall_v, hall_w};
    assign active_hall = dir ? ~hall_state : hall_state;

    always @(*) begin

        req_u_h = 1'b0;
        req_u_l = 1'b0;

        req_v_h = 1'b0;
        req_v_l = 1'b0;

        req_w_h = 1'b0;
        req_w_l = 1'b0;

        if (pwm_en && !any_fault) begin

            // BRUSHED DC MOTOR
            if (motor_type == 1'b0) begin

                if (!dir) begin
                    req_u_h = pwm_raw;
                    req_v_l = 1'b1;
                end
                else begin
                    req_v_h = pwm_raw;
                    req_u_l = 1'b1;
                end
            end

            // THREE-PHASE BLDC MOTOR
            else begin

                case (active_hall)

                    3'b101: begin
                        req_u_h = pwm_raw;
                        req_v_l = 1'b1;
                    end

                    3'b100: begin
                        req_u_h = pwm_raw;
                        req_w_l = 1'b1;
                    end

                    3'b110: begin
                        req_v_h = pwm_raw;
                        req_w_l = 1'b1;
                    end

                    3'b010: begin
                        req_v_h = pwm_raw;
                        req_u_l = 1'b1;
                    end

                    3'b011: begin
                        req_w_h = pwm_raw;
                        req_u_l = 1'b1;
                    end

                    3'b001: begin
                        req_w_h = pwm_raw;
                        req_v_l = 1'b1;
                    end

                    default: begin
                        // Invalid Hall state: all outputs OFF
                        req_u_h = 1'b0;
                        req_u_l = 1'b0;
                        req_v_h = 1'b0;
                        req_v_l = 1'b0;
                        req_w_h = 1'b0;
                        req_w_l = 1'b0;
                    end
                endcase
            end
        end
    end

endmodule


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
