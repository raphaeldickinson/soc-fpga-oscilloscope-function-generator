transcript off
onbreak {quit -force}
onerror {quit -force}
transcript on

asim +access +r +m+ZynqQWithPwm  -L xil_defaultlib -L xilinx_vip -L xpm -L axi_infrastructure_v1_1_0 -L axi_vip_v1_1_23 -L processing_system7_vip_v1_0_25 -L smartconnect_v1_0 -L proc_sys_reset_v5_0_17 -L axi_register_slice_v2_1_37 -L xilinx_vip -L unisims_ver -L unimacro_ver -L secureip -O5 xil_defaultlib.ZynqQWithPwm xil_defaultlib.glbl

do {ZynqQWithPwm.udo}

run 1000ns

endsim

quit -force
