
`timescale 1ns/1ps

module pwm_verification_tb;

    reg clk;
    reg rst_n;
    reg pwm_en;
    reg load;
    reg any_fault;
    reg [7:0] prescale_in;
    reg [7:0] duty_in;
    reg soft_start_en;
    reg dual_edge_en;

    wire pwm_raw;
    wire [7:0] count_out;
    wire soft_done_out;
    wire count_dir_out;

    integer period_cycles;
    integer high_cycles;
    integer i;
    reg previous_pwm;
    reg started;
    reg finished;

    pwm_timebase DUT (
        .clk(clk),
        .rst_n(rst_n),
        .pwm_en(pwm_en),
        .load(load),
        .any_fault(any_fault),
        .prescale_in(prescale_in),
        .duty_in(duty_in),
        .soft_start_en(soft_start_en),
        .dual_edge_en(dual_edge_en),
        .pwm_raw(pwm_raw),
        .count_out(count_out),
        .soft_done_out(soft_done_out),
        .count_dir_out(count_dir_out)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task run_pwm_test;
        input [7:0] test_duty;
        real measured_duty;
        begin
            // Reset between duty tests
            @(negedge clk);
            rst_n = 0;
            pwm_en = 0;
            load = 0;
            duty_in = test_duty;

            repeat (3) @(negedge clk);

            rst_n = 1;
            pwm_en = 1;

            load = 1;
            @(negedge clk);
            load = 0;

            // Wait until PWM starts
            started = 0;
            finished = 0;
            previous_pwm = 0;
            period_cycles = 0;
            high_cycles = 0;

            for (i = 0; i < 1100; i = i + 1) begin
                @(posedge clk);
                #1;

                if (!started) begin
                    if (!previous_pwm && pwm_raw) begin
                        started = 1;

                        // Include the first rising-edge sample
                        period_cycles = 1;
                        high_cycles = 1;
                    end
                end
                else if (!previous_pwm && pwm_raw) begin
                    finished = 1;
                    i = 1100;
                end
                else begin
                    period_cycles = period_cycles + 1;

                    if (pwm_raw)
                        high_cycles = high_cycles + 1;
                end

                previous_pwm = pwm_raw;
            end

            if (!finished) begin
                $display("FAIL: PWM period not detected");
                $finish;
            end

            measured_duty =
                (high_cycles * 100.0) / period_cycles;

            $display("--------------------------------");
            $display("Duty input       : %0d", test_duty);
            $display("PWM period       : %0d clocks",
                     period_cycles);
            $display("PWM high time    : %0d clocks",
                     high_cycles);
            $display("Measured duty    : %0.2f%%",
                     measured_duty);

            if (period_cycles != 510)
                $display("FAIL: Incorrect PWM period");
            else
                $display("PASS: PWM period");

            if (high_cycles != (2 * test_duty + 1))
                $display("WARNING: High-time differs from expected");
            else
                $display("PASS: PWM high-time");

        end
    endtask

    initial begin
        rst_n = 0;
        pwm_en = 0;
        load = 0;
        any_fault = 0;
        prescale_in = 0;
        duty_in = 0;
        soft_start_en = 0;
        dual_edge_en = 1;

        $dumpfile("pwm_verification.vcd");
        $dumpvars(0, pwm_verification_tb);

        run_pwm_test(8'd64);
        run_pwm_test(8'd128);
        run_pwm_test(8'd192);

        $display("--------------------------------");
        $display("PWM VERIFICATION COMPLETED");
        $display("--------------------------------");

        $finish;
    end

endmodule
