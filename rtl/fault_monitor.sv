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