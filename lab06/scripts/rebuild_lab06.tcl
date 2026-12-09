################################################################################
# rebuild_lab06.tcl - EENG 484 Lab 6
# After build_scopeFg_ip.tcl has packaged a new revision of scopeFg_ip:
# upgrade the IP in the lab06 block design, rebuild the bitstream, export the
# .xsa and a PDF of the block design for the report.
################################################################################
set root C:/Users/maitr/Documents/EENG484
catch {close_project}
open_project $root/lab06/lab06.xpr
update_ip_catalog -rebuild

set bdFile [lindex [get_files -filter {FILE_TYPE == "Block Designs"}] 0]
open_bd_design $bdFile
report_ip_status -name ip_status_lab06
set ips [get_ips -filter {IPDEF =~ *scopeFg_ip*}]
puts "upgrading $ips"
upgrade_ip $ips
# An upgrade keeps the instance's old parameter values; revision 2 has 32
# registers, so the AXI address width must be 7.
set_property CONFIG.C_S00_AXI_ADDR_WIDTH 7 [get_bd_cells scopeFg_ip_0]
puts "scopeFg_ip_0 address width: [get_property CONFIG.C_S00_AXI_ADDR_WIDTH [get_bd_cells scopeFg_ip_0]]"
validate_bd_design
save_bd_design

file mkdir $root/lab06/report/figures
write_bd_layout -force -format pdf -orientation landscape $root/lab06/report/figures/block_design.pdf
write_bd_layout -force -format svg $root/lab06/report/figures/block_design.svg

generate_target all $bdFile
reset_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 8
wait_on_run impl_1
puts "impl_1: [get_property STATUS [get_runs impl_1]]"
open_run impl_1
report_timing_summary -max_paths 5 -file $root/lab06/timing_summary.txt
report_utilization -file $root/lab06/utilization.txt
write_hw_platform -fixed -include_bit -force -file $root/lab06/lab06_wrapper.xsa
puts "### REBUILD DONE"
