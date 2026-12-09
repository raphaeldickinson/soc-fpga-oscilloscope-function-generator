# SoC FPGA Oscilloscope and Function Generator

A two-channel digital oscilloscope and a two-channel function generator on a Xilinx Zynq-7010 (ALINX AX7010 board), built for EENG 484 Advanced Digital Design at Colorado School of Mines.

The programmable logic holds one custom AXI4-Lite peripheral, `scopeFg_ip`. It samples two channels with an AD7606 ADC (AN706 module), draws both traces on an HDMI monitor at 1280 x 720, measures the frequency and peak-to-peak voltage of each channel, keeps the last 16,384 sample pairs in block RAM, and generates sine or sinc waveforms by direct digital synthesis and PWM with exactly 1 Hz frequency resolution. The ARM Cortex-A9 runs a serial menu (UART1, 115200 baud) for function generator control with linear sweeps, oscilloscope control, a live measurement display, and a 16,384-point FFT.

The full write-up is in `lab06/report/SoC_FPGA_Oscilloscope_and_Function_Generator/` (LaTeX source, figures, and PDF).

## Repository layout

| Path | Contents |
| --- | --- |
| `lab06/` | Vivado 2026.1 project (`lab06.xpr`), block design `ZynqQWithPwm`, implementation results, exported hardware (`lab06_wrapper.xsa`) |
| `lab06/files/` | Standalone copies of the IP HDL, constraints, testbenches, firmware source, and schematic drawings |
| `lab06/ip_build/` | Vivado project used to package `scopeFg_ip` |
| `lab06/scripts/` | Tcl and Python scripts that build the IP, the Vivado project, and the Vitis workspace |
| `lab06/report/` | Report (IEEE format) and diagrams exported from Vivado |
| `ip_repo/scopeFg_ip_1_0/` | Packaged `scopeFg_ip` (version register `0x00060002`) |
| `RD_hdmi_ip2020/` | Real Digital HDMI transmitter IP used inside `scopeFg_ip` |
| `Vitis_lab06/` | Vitis 2026.1 workspace: platform `scopeFg_platform` and application `scopeFg_application` |

## Opening the projects

1. Open `lab06/lab06.xpr` in Vivado 2026.1. The project finds `ip_repo/` and `RD_hdmi_ip2020/` through relative paths, so keep the folder layout as it is.
2. The bitstream is in `lab06/lab06.runs/impl_1/`. To rebuild, run synthesis, implementation, and Generate Bitstream, then export the hardware with the bitstream included.
3. Open `Vitis_lab06/` as the workspace in Vitis 2026.1. The firmware source is `Vitis_lab06/scopeFg_application/src/helloworld.c`. Vitis stores some absolute paths, so after cloning to a new location it may be simpler to create a new platform from `lab06/lab06_wrapper.xsa` and a new application, then copy `helloworld.c` into it.
4. Program the board, run the application, and open a serial terminal at 115200 baud, 8N1, no flow control. Press `?` in any menu to list the commands.

## Hardware connections

| Signal | Location |
| --- | --- |
| ADC (AN706 / AD7606), channels 1 and 2 | Expansion header J10 |
| Function generator channel 1 PWM | J11 pin 3 (F17) |
| Function generator channel 2 PWM | J11 pin 4 (F16) |
| Display | On-board HDMI port |

Each PWM output needs an external RC low-pass filter. The sine output is centered near 1.65 V, and a disabled channel outputs 0 V.

## Notes

The generic building blocks (counters, comparators, registers, multiplexers, `flagRegister`) come from the course material, and `RD_hdmi_ip2020/` is Real Digital's HDMI IP.
