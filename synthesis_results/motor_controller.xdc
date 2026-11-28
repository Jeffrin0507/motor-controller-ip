
# =====================================================
# Motor Controller IP - Timing Constraints
# Target FPGA: Xilinx Artix-7 (xc7a35tcpg236-1)
# Clock Frequency: 100 MHz
# Clock Period: 10 ns
# ===================================================
# Primary clock constraint
create_clock -name sys_clk -period 10.000 [get_ports clk]

# Clock uncertainty (100 ps)
set_clock_uncertainty 0.100 [get_clocks sys_clk]

# Input and output delays are intentionally not specified
# because external interface timing requirements are unknown.
