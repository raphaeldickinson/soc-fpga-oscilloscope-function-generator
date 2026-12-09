################################################################################
# scopeFg.xdc - EENG 484 Lab 6 - ALINX AX7010, AN706 on J10, PWMs on J11
#
# Constraints for the block design wrapper.  The port names are the names
# "Make External" gives the scopeFg_ip pins in the block design (pin name
# plus _0).  If your external ports are named differently, change the
# names here to match (Block Design -> select the port -> External Port
# Properties).
#
# There is no PL clock pin here: the IP runs on FCLK_CLK0 (50 MHz) from the
# Zynq PS, which Vivado constrains itself as clk_fpga_0.
################################################################################

#-------------------------------------------------------------------------------
# Function generator PWM outputs -> RC low-pass filters
#   pwm1_0  J11-3  EX_IO2_1N  F17   (the Lab 5 PWM pin)
#   pwm2_0  J11-4  EX_IO2_1P  F16
#-------------------------------------------------------------------------------
set_property PACKAGE_PIN F17 [get_ports {pwm1_0}]
set_property IOSTANDARD LVCMOS33 [get_ports {pwm1_0}]

set_property PACKAGE_PIN F16 [get_ports {pwm2_0}]
set_property IOSTANDARD LVCMOS33 [get_ports {pwm2_0}]

#-------------------------------------------------------------------------------
# AN706 (AD7606) control and status
#   AN706 J9 pin -> AX7010 J10 pin (same number) -> net -> Zynq pin
#-------------------------------------------------------------------------------
# J10-5  EX_IO1_2N  CONVSTAB
set_property PACKAGE_PIN R14 [get_ports {an7606convst_0}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606convst_0}]
# J10-7  EX_IO1_3N  RD
set_property PACKAGE_PIN Y17 [get_ports {an7606rd_0}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606rd_0}]
# J10-8  EX_IO1_3P  RESET
set_property PACKAGE_PIN Y16 [get_ports {an7606reset_0}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606reset_0}]
# J10-9  EX_IO1_4N  BUSY
set_property PACKAGE_PIN W15 [get_ports {an7606busy_0}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606busy_0}]
# J10-10 EX_IO1_4P  CS
set_property PACKAGE_PIN V15 [get_ports {an7606cs_0}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606cs_0}]

# Oversampling select OS[2:0]
# J10-4  EX_IO1_1P  OS0
set_property PACKAGE_PIN W18 [get_ports {an7606od_0[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606od_0[0]}]
# J10-3  EX_IO1_1N  OS1
set_property PACKAGE_PIN W19 [get_ports {an7606od_0[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606od_0[1]}]
# J10-6  EX_IO1_2P  OS2
set_property PACKAGE_PIN P14 [get_ports {an7606od_0[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606od_0[2]}]

#-------------------------------------------------------------------------------
# AN706 (AD7606) data bus DB[15:0]
#-------------------------------------------------------------------------------
# J10-15 EX_IO1_7N  DB0
set_property PACKAGE_PIN U15 [get_ports {an7606data_0[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[0]}]
# J10-16 EX_IO1_7P  DB1
set_property PACKAGE_PIN U14 [get_ports {an7606data_0[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[1]}]
# J10-17 EX_IO1_8N  DB2
set_property PACKAGE_PIN P16 [get_ports {an7606data_0[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[2]}]
# J10-18 EX_IO1_8P  DB3
set_property PACKAGE_PIN P15 [get_ports {an7606data_0[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[3]}]
# J10-19 EX_IO1_9N  DB4
set_property PACKAGE_PIN U17 [get_ports {an7606data_0[4]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[4]}]
# J10-20 EX_IO1_9P  DB5
set_property PACKAGE_PIN T16 [get_ports {an7606data_0[5]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[5]}]
# J10-21 EX_IO1_10N DB6
set_property PACKAGE_PIN V18 [get_ports {an7606data_0[6]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[6]}]
# J10-22 EX_IO1_10P DB7
set_property PACKAGE_PIN V17 [get_ports {an7606data_0[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[7]}]
# J10-23 EX_IO1_11N DB8
set_property PACKAGE_PIN T15 [get_ports {an7606data_0[8]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[8]}]
# J10-24 EX_IO1_11P DB9
set_property PACKAGE_PIN T14 [get_ports {an7606data_0[9]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[9]}]
# J10-25 EX_IO1_12N DB10
set_property PACKAGE_PIN V13 [get_ports {an7606data_0[10]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[10]}]
# J10-26 EX_IO1_12P DB11
set_property PACKAGE_PIN U13 [get_ports {an7606data_0[11]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[11]}]
# J10-27 EX_IO1_13N DB12
set_property PACKAGE_PIN W13 [get_ports {an7606data_0[12]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[12]}]
# J10-28 EX_IO1_13P DB13
set_property PACKAGE_PIN V12 [get_ports {an7606data_0[13]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[13]}]
# J10-29 EX_IO1_14N DB14
set_property PACKAGE_PIN U12 [get_ports {an7606data_0[14]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[14]}]
# J10-30 EX_IO1_14P DB15
set_property PACKAGE_PIN T12 [get_ports {an7606data_0[15]}]
set_property IOSTANDARD LVCMOS33 [get_ports {an7606data_0[15]}]

#------------------------------------------------------------------------------
# HDMI TMDS differential pairs.  Only the P side needs a PACKAGE_PIN; Vivado
# places the matching N side of each pair automatically.  The OBUFDS buffers
# that drive these pins are inside the hdmi_tx_0 IP.
#------------------------------------------------------------------------------
set_property IOSTANDARD TMDS_33 [get_ports {tmdsDataN_0[0]}]
set_property PACKAGE_PIN V20 [get_ports {tmdsDataP_0[0]}]
set_property IOSTANDARD TMDS_33 [get_ports {tmdsDataP_0[0]}]

set_property IOSTANDARD TMDS_33 [get_ports {tmdsDataN_0[1]}]
set_property PACKAGE_PIN T20 [get_ports {tmdsDataP_0[1]}]
set_property IOSTANDARD TMDS_33 [get_ports {tmdsDataP_0[1]}]

set_property IOSTANDARD TMDS_33 [get_ports {tmdsDataN_0[2]}]
set_property PACKAGE_PIN N20 [get_ports {tmdsDataP_0[2]}]
set_property IOSTANDARD TMDS_33 [get_ports {tmdsDataP_0[2]}]

set_property IOSTANDARD TMDS_33 [get_ports {tmdsClkN_0}]
set_property PACKAGE_PIN N18 [get_ports {tmdsClkP_0}]
set_property IOSTANDARD TMDS_33 [get_ports {tmdsClkP_0}]

#------------------------------------------------------------------------------
# HDMI output enable (driven '1' by the design)
#------------------------------------------------------------------------------
set_property PACKAGE_PIN V16 [get_ports {hdmiOen_0}]
set_property IOSTANDARD LVCMOS33 [get_ports {hdmiOen_0}]

#-------------------------------------------------------------------------------
# Clock domain crossing
# clk_fpga_0 (50 MHz, AXI bus, AD7606 FSM, function generator) writes BRAM
# port A; the clocking wizard's video clocks read port B.  The other
# signals that cross (trigger level, ch1/ch2 trace enables) are register
# bits the ARM changes rarely; a changed value shows up within a frame.
# Treat clk_fpga_0 as asynchronous to the video clocks so Vivado does not
# report false failures between them; the videoClk <-> videoClk5x paths
# inside the HDMI IP stay fully timed.
#-------------------------------------------------------------------------------
set_clock_groups -name clk_async -asynchronous -group [get_clocks clk_fpga_0]
