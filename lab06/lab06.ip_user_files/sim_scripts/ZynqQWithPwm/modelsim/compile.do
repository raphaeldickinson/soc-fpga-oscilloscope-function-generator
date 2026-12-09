vlib modelsim_lib/work
vlib modelsim_lib/msim

vlib modelsim_lib/msim/xilinx_vip
vlib modelsim_lib/msim/xpm
vlib modelsim_lib/msim/xil_defaultlib
vlib modelsim_lib/msim/axi_infrastructure_v1_1_0
vlib modelsim_lib/msim/axi_vip_v1_1_23
vlib modelsim_lib/msim/processing_system7_vip_v1_0_25
vlib modelsim_lib/msim/smartconnect_v1_0
vlib modelsim_lib/msim/proc_sys_reset_v5_0_17
vlib modelsim_lib/msim/axi_register_slice_v2_1_37

vmap xilinx_vip modelsim_lib/msim/xilinx_vip
vmap xpm modelsim_lib/msim/xpm
vmap xil_defaultlib modelsim_lib/msim/xil_defaultlib
vmap axi_infrastructure_v1_1_0 modelsim_lib/msim/axi_infrastructure_v1_1_0
vmap axi_vip_v1_1_23 modelsim_lib/msim/axi_vip_v1_1_23
vmap processing_system7_vip_v1_0_25 modelsim_lib/msim/processing_system7_vip_v1_0_25
vmap smartconnect_v1_0 modelsim_lib/msim/smartconnect_v1_0
vmap proc_sys_reset_v5_0_17 modelsim_lib/msim/proc_sys_reset_v5_0_17
vmap axi_register_slice_v2_1_37 modelsim_lib/msim/axi_register_slice_v2_1_37

vlog -work xilinx_vip  -incr -mfcu  -sv -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L xilinx_vip "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"C:/Xilinx/2026.1/Vivado/data/xilinx_vip/hdl/axi4stream_vip_axi4streampc.sv" \
"C:/Xilinx/2026.1/Vivado/data/xilinx_vip/hdl/axi_vip_axi4pc.sv" \
"C:/Xilinx/2026.1/Vivado/data/xilinx_vip/hdl/xil_common_vip_pkg.sv" \
"C:/Xilinx/2026.1/Vivado/data/xilinx_vip/hdl/axi4stream_vip_pkg.sv" \
"C:/Xilinx/2026.1/Vivado/data/xilinx_vip/hdl/axi_vip_pkg.sv" \
"C:/Xilinx/2026.1/Vivado/data/xilinx_vip/hdl/axi4stream_vip_if.sv" \
"C:/Xilinx/2026.1/Vivado/data/xilinx_vip/hdl/axi_vip_if.sv" \
"C:/Xilinx/2026.1/Vivado/data/xilinx_vip/hdl/clk_vip_if.sv" \
"C:/Xilinx/2026.1/Vivado/data/xilinx_vip/hdl/rst_vip_if.sv" \

vlog -work xpm  -incr -mfcu  -sv -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L xilinx_vip "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"C:/Xilinx/2026.1/Vivado/data/ip/xpm/xpm_cdc/hdl/xpm_cdc.sv" \
"C:/Xilinx/2026.1/Vivado/data/ip/xpm/xpm_fifo/hdl/xpm_fifo.sv" \
"C:/Xilinx/2026.1/Vivado/data/ip/xpm/xpm_memory/hdl/xpm_memory.sv" \

vcom -work xpm  -93  \
"C:/Xilinx/2026.1/Vivado/data/ip/xpm/xpm_VCOMP.vhd" \

vcom -work xil_defaultlib  -93  \
"../../../bd/ZynqQWithPwm/ipshared/c0f1/hdl/enhancedPwm_AXI_slave_lite_v1_0_S00_AXI.vhd" \
"../../../bd/ZynqQWithPwm/ipshared/c0f1/src/basicBuildingBlocksVhdl_package.vhd" \
"../../../bd/ZynqQWithPwm/ipshared/c0f1/src/enhancedPwm.vhd" \
"../../../bd/ZynqQWithPwm/ipshared/c0f1/src/genericComparator.vhd" \
"../../../bd/ZynqQWithPwm/ipshared/c0f1/src/genericCounter.vhd" \
"../../../bd/ZynqQWithPwm/ipshared/c0f1/hdl/enhancedPwm_AXI.vhd" \
"../../../bd/ZynqQWithPwm/ipshared/c0f1/src/genericRegister.vhd" \
"../../../bd/ZynqQWithPwm/ip/ZynqQWithPwm_enhancedPwm_AXI_0_0/sim/ZynqQWithPwm_enhancedPwm_AXI_0_0.vhd" \

vlog -work axi_infrastructure_v1_1_0  -incr -mfcu  "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl/axi_infrastructure_v1_1_vl_rfs.v" \

vlog -work axi_vip_v1_1_23  -incr -mfcu  -sv -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L xilinx_vip "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/4d28/hdl/axi_vip_v1_1_vl_rfs.sv" \

vlog -work processing_system7_vip_v1_0_25  -incr -mfcu  -sv -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L xilinx_vip "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl/processing_system7_vip_v1_0_vl_rfs.sv" \

vlog -work xil_defaultlib  -incr -mfcu  "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../bd/ZynqQWithPwm/ip/ZynqQWithPwm_processing_system7_0_0/sim/ZynqQWithPwm_processing_system7_0_0.v" \
"../../../bd/ZynqQWithPwm/ip/ZynqQWithPwm_axi_smc_1/bd_0/sim/bd_b8e2.v" \

vlog -work smartconnect_v1_0  -incr -mfcu  -sv -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L xilinx_vip "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/sc_util_v1_0_vl_rfs.sv" \

vcom -work proc_sys_reset_v5_0_17  -93  \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/9438/hdl/proc_sys_reset_v5_0_rfs.vhd" \

vcom -work smartconnect_v1_0  -93  \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/21d5/hdl/sc_ultralite_v1_0_rfs.vhd" \

vlog -work smartconnect_v1_0  -incr -mfcu  -sv -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L xilinx_vip "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/21d5/hdl/sc_ultralite_v1_0_rfs.sv" \

vlog -work xil_defaultlib  -incr -mfcu  -sv -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L xilinx_vip "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../bd/ZynqQWithPwm/ip/ZynqQWithPwm_axi_smc_1/bd_0/ip/ip_0/sim/bd_b8e2_sc_ul_0.sv" \

vlog -work smartconnect_v1_0  -incr -mfcu  -sv -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L xilinx_vip "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/3d9a/hdl/sc_mmu_v1_0_vl_rfs.sv" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/7785/hdl/sc_transaction_regulator_v1_0_vl_rfs.sv" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/3051/hdl/sc_si_converter_v1_0_vl_rfs.sv" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/sc_node_v1_0_vl_rfs.sv" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/0848/hdl/sc_switchboard_v1_0_vl_rfs.sv" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/852f/hdl/sc_axi2sc_v1_0_vl_rfs.sv" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/fca9/hdl/sc_sc2axi_v1_0_vl_rfs.sv" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/c7d2/hdl/sc_exit_v1_0_vl_rfs.sv" \

vlog -work axi_register_slice_v2_1_37  -incr -mfcu  "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/8c55/hdl/axi_register_slice_v2_1_rfs.v" \

vlog -work xil_defaultlib  -incr -mfcu  -sv -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L xilinx_vip "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/ec67/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/df05/hdl" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/f0b6/hdl/verilog" "+incdir+../../../../lab05.gen/sources_1/bd/ZynqQWithPwm/ipshared/00fe/hdl/verilog" "+incdir+../../../../../../../../../Xilinx/2026.1/Vivado/data/rsb/busdef" "+incdir+C:/Xilinx/2026.1/Vivado/data/xilinx_vip/include" \
"../../../bd/ZynqQWithPwm/ip/ZynqQWithPwm_axi_smc_1/sim/ZynqQWithPwm_axi_smc_1.sv" \

vcom -work xil_defaultlib  -93  \
"../../../bd/ZynqQWithPwm/ip/ZynqQWithPwm_rst_ps7_0_50M_1/sim/ZynqQWithPwm_rst_ps7_0_50M_1.vhd" \
"../../../bd/ZynqQWithPwm/sim/ZynqQWithPwm.vhd" \

vlog -work xil_defaultlib \
"glbl.v"

