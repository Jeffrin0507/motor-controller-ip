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
