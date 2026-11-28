# ASIC-Oriented Design of Motor Controller IP

## Project Overview

This project focuses on the design and verification of an advanced PWM-based motor controller IP core using Verilog HDL.

The controller is designed to generate complementary PWM signals for motor control, provide configurable deadband insertion, support BLDC motor commutation, and implement fault-monitoring mechanisms for improved operational protection.

The RTL design is functionally verified using Icarus Verilog and EPWave. FPGA synthesis is performed using Xilinx Vivado 2023.2, targeting the Artix-7 FPGA family.

## Problem
Software Latency Risks: Relying on software to detect faults is too slow in motor drive , risking immediate, catastrophic hardware destruction from overcurrent or short circuits.

Lack of Integral Safety: Generic PWM solutions lack native deadband generation and dedicated hardware watchdogs, leading to complex and error-prone external circuitry.

SoC-Level Integration: Proposes a unified, chip-level architecture that integrates the control logic and safety blocks onto a single piece of silicon, significantly reducing PCB routing complexity.

Minimized Propagation Delay: Eliminates software-to-hardware communication bottlenecks by executing real-time fault gating and deadband control natively in hardware at the sub-microsecond level.

## Solution

Unified SoC Architecture: Delivers a silicon-ready, hardware-autonomous PWM controller IP designed for high-precision, center-aligned automotive motor drives.

Zero-Latency Protection: Bypasses slow software loops by routing fault sensors directly to hardware latches for sub-microsecond emergency shutdowns.

Integrated Circuit Safeguards: Integrates a programmable deadband generator and soft-start engine to eliminate inverter short-circuits and suppress high inrush currents.

Streamlined SoC Telemetry: Consolidates encoder speed feedback and multi-fault diagnostics into a single 8-bit status vector to minimize CPU processing overhead.

## Key Features

- **PWM Generation:** Configurable PWM generation with duty-cycle control.
- **Dual-Edge PWM:** Supports dual-edge PWM operation.
- **Deadband Generation:** Inserts configurable deadband between complementary switching signals to help prevent shoot-through.
- **BLDC Motor Commutation:** Supports six-step commutation using Hall sensor inputs.
- **Fault Monitoring:** Detects overcurrent, overvoltage, overtemperature and motor stall conditions.
- **Watchdog Monitoring:** Includes watchdog timeout detection.
- **Fault Latching:** Maintains fault status until the fault condition is cleared.
- **Soft Start:** Supports gradual PWM activation.
- **Speed Feedback:** Accepts and provides speed feedback information.

## Project Architecture

The design consists of the following major RTL modules:

| Module               | Description                                                |
| -------------------- | ---------------------------------------------------------- |
| `pwm_controller_adv` | Top-level motor controller module                          |
| `pwm_timebase`       | Generates the PWM timing base                              |
| `deadband_gen`       | Generates complementary signals with configurable deadband |
| `motor_commutation`  | Handles BLDC motor phase commutation                       |
| `fault_monitor`      | Monitors fault conditions and manages fault status         |

## Repository Structure

```text
motor_control_ip/
│
├── rtl/
│   ├── combined_rtl.sv
│   ├── deadband_gen.sv
│   ├── fault_monitor.sv
│   ├── motor_commutation.sv
│   ├── pwm_controller_adv.sv
│   └── pwm_timebase.sv
│
├── tb/
│   ├── deadband_tb.sv
│   ├── fault_verification_tb.sv
│   ├── motor_controller_tb.sv
│   └── pwm_verification_tb.sv
│
├── simulated_output_results/
│   ├── deadband.rpt
│   ├── fault_verification.rpt
│   ├── motor_controller_tb.rpt
│   └── pwm_verification.rpt
│
├── synthesis_results/
│   ├── utilization_report.txt
│   ├── timing_report.txt
│   └── pwm_controller.xdc
│
└── README.md
```

*Note: Keep only the RTL files actually used in your final design. Avoid importing `combined_rtl.sv` together with separate files if it duplicates their module definitions.*

## Simulation and Verification

RTL simulation is performed using:

- Icarus Verilog
- EPWave

### Verification Summary

| Test                           | Result |
| ------------------------------ | ------ |
| Reset functionality            | PASS   |
| PWM generation                 | PASS   |
| PWM output activity            | PASS   |
| Soft-start operation           | PASS   |
| BLDC six-step commutation      | PASS   |
| Invalid Hall-state handling    | PASS   |
| Overcurrent protection         | PASS   |
| Overvoltage detection          | PASS   |
| Overtemperature detection      | PASS   |
| Motor stall detection          | PASS   |
| Watchdog timeout               | PASS   |
| Speed feedback                 | PASS   |
| Deadband interval verification | PASS   |
| Fault latching and recovery    | PASS   |

The dedicated deadband test verified a configured deadband of two clock cycles for the tested switching transition.

The dedicated fault verification test confirmed overcurrent shutdown, fault latching, active-fault priority over clearing, and recovery after the fault input was deasserted.

### PWM Measurement Results

PWM timing was measured using a dedicated testbench with prescale set to zero.

| Duty Input | PWM Period | Measured High Time | Measured Duty |
| ---------: | ---------: | -----------------: | ------------: |
|         64 | 510 clocks |         129 clocks |        25.29% |
|        128 | 510 clocks |         257 clocks |        50.39% |
|        192 | 510 clocks |         385 clocks |        75.49% |

The measured PWM period and high-time values passed the configured testbench checks.

## FPGA Synthesis

FPGA synthesis was performed using **Xilinx Vivado 2023.2**.

### Target Device

- FPGA Family: Xilinx Artix-7
- Device: `xc7a35tcpg236-1`
- Top Module: `pwm_controller_adv`

### Resource Utilization

| Resource        | Used | Available | Utilization |
| --------------- | ---: | --------: | ----------: |
| Slice LUTs      |  132 |    20,800 |       0.63% |
| Slice Registers |  106 |    41,600 |       0.25% |
| Block RAM       |    0 |        50 |          0% |
| DSPs            |    0 |        90 |          0% |
| BUFGCTRL        |    1 |        32 |       3.13% |
| Bonded IOB      |   87 |       106 |      82.08% |

The synthesized design uses a relatively small proportion of the available LUT and register resources on the selected FPGA.

### Timing Constraints

A 100 MHz primary clock constraint is specified in the XDC file.

```tcl
create_clock -name sys_clk -period 10.000 [get_ports clk]
```

This defines a 10 ns clock period for timing analysis. The constraint represents the intended timing target and does not by itself establish that the design meets 100 MHz timing.

### Timing Analysis Results

Timing analysis was performed using Xilinx Vivado 2023.2 with a 100 MHz clock constraint (10 ns clock period).

| Timing Parameter | Result | Status |
|---|---:|---|
| Target Clock Frequency | 100 MHz | — |
| Clock Period | 10 ns | — |
| Worst Negative Slack (WNS) | +4.548 ns | PASS |
| Worst Hold Slack (WHS) | +0.046 ns | PASS |

The positive WNS indicates that the analysed design paths satisfy the setup timing requirement. The positive WHS indicates that the analysed paths also satisfy the hold timing requirement.

The timing results indicate that the synthesized design meets the specified 100 MHz timing target under the applied constraints.

## Current Project Status

| Development Stage | Status |
|---|---|
| RTL design | Completed |
| Functional simulation | Completed |
| PWM verification | Completed |
| Deadband verification | Completed |
| Fault verification | Completed for tested scenarios |
| FPGA synthesis | Completed |
| 100 MHz timing analysis | Passed (reported WNS and WHS) |
| FPGA hardware testing | Not performed |
| ASIC physical design | Not performed |

## Tools and Technologies

- Verilog HDL / SystemVerilog
- Visual Studio Code
- Icarus Verilog
- EPWave
- Xilinx Vivado 2023.2
- Xilinx Artix-7 FPGA target

## Current Project Status

| Development Stage     | Status                                  |
| --------------------- | --------------------------------------- |
| RTL design            | Completed                               |
| Functional simulation | Completed                               |
| PWM verification      | Completed                               |
| Deadband verification | Completed                               |
| Fault verification    | Completed for tested scenarios          |
| FPGA synthesis        | Completed                               |
| Timing analysis       | To be evaluated using the timing report |
| FPGA hardware testing | Not performed                           |
| ASIC physical design  | Not performed                           |

## Limitations and Future Enhancements

- Perform more comprehensive verification across all fault conditions and operating modes.
- Quantitatively verify centre-aligned PWM behaviour.
- Analyse timing using the 100 MHz clock constraint.
- Explore ASIC standard-cell synthesis using a suitable technology library.
- Perform physical implementation and hardware validation in future development stages.
- Integrate the controller with a suitable motor driver and hardware platform for experimental validation.

## Conclusion

This project demonstrates the RTL design, simulation-based functional verification, and FPGA synthesis of a configurable motor controller IP core.

The design integrates PWM generation, deadband insertion, BLDC commutation, and fault-monitoring functionality into a modular digital controller architecture.

The simulation and synthesis results provide an initial foundation for further development towards ASIC-oriented implementation and hardware validation.

---

**Project:** ASIC-Oriented Design of Motor Controller IP
**Track:** Digital Frontier
**Hackathon:** Silicon Sprint 2026
