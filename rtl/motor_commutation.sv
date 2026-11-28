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
