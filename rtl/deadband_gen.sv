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
