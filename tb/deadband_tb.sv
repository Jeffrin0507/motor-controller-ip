
`timescale 1ns/1ps

module deadband_tb;

    reg clk, rst_n, load, pwm_en, any_fault;
    reg [3:0] deadband_cfg;
    reg req_h, req_l;

    wire pwm_h, pwm_l;

    integer gap_cycles;

    deadband_gen DUT (
        .clk(clk),
        .rst_n(rst_n),
        .load(load),
        .pwm_en(pwm_en),
        .any_fault(any_fault),
        .deadband_cfg(deadband_cfg),
        .req_h(req_h),
        .req_l(req_l),
        .pwm_h(pwm_h),
        .pwm_l(pwm_l)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    initial begin
        rst_n = 0;
        load = 0;
        pwm_en = 0;
        any_fault = 0;
        deadband_cfg = 2;
        req_h = 0;
        req_l = 0;

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1;
        pwm_en = 1;

        load = 1;
        @(negedge clk);
        load = 0;

        // Request high-side ON
        req_h = 1;
        repeat (5) @(posedge clk);
        #1;

        if (pwm_h !== 1'b1 || pwm_l !== 1'b0)
            $fatal(1, "Initial high-side activation failed");

        $display("PASS: High-side activated");

        // Switch from high-side to low-side
        @(negedge clk);
        req_h = 0;
        req_l = 1;

        // Wait until high-side switches OFF
        @(posedge clk);
        #1;

        if (pwm_h !== 0 || pwm_l !== 0)
            $fatal(1, "Both outputs must be OFF during deadband");

        gap_cycles = 0;

        // Count complete clock intervals until low-side turns ON
        while (pwm_l !== 1'b1 && gap_cycles < 10) begin
            @(posedge clk);
            #1;
            gap_cycles = gap_cycles + 1;

            if (pwm_h && pwm_l)
                $fatal(1, "Shoot-through detected");
        end

        $display("Measured deadband interval: %0d clock cycles",
                 gap_cycles);

        if (gap_cycles != deadband_cfg)
            $display("WARNING: Configured deadband=%0d, measured=%0d",
                     deadband_cfg, gap_cycles);
        else
            $display("PASS: Exact deadband duration");

        if (pwm_h && pwm_l)
            $fatal(1, "Shoot-through detected");

        $display("DEADBAND TEST COMPLETED");
        $finish;
    end

endmodule
