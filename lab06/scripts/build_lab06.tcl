################################################################################
# build_lab06.tcl - EENG 484 Lab 6
# Opens lab06/lab06.xpr (Save As copy of Lab 5), swaps enhancedPwm_AXI
# for scopeFg_ip in the block design, adds scopeFg.xdc and starts the
# bitstream run.
################################################################################
set root C:/Users/maitr/Documents/EENG484

if {![file exists $root/ip_repo/scopeFg_ip_1_0/component.xml]} {
    error "Run build_scopeFg_ip.tcl first"
}
catch {close_project}

puts "### 1. open the lab06 project (your Save As copy of Lab 5)"
open_project $root/lab06/lab06.xpr
puts "now in [get_property DIRECTORY [current_project]]/[get_property NAME [current_project]].xpr"

set_property ip_repo_paths [list $root/ip_repo $root/RD_hdmi_ip2020 $root/myRepo] [current_project]
update_ip_catalog -rebuild

puts "### 2. sources: keep only the block design and its wrapper"
# The Lab 5 project also listed the loose Lab 3/4/5 VHDL files from EENG484
# and the enhancedPwm_AXI sources.  Lab 6's logic lives inside scopeFg_ip,
# so these are removed from this project (the files themselves stay).
foreach f [get_files -quiet -norecurse -of_objects [get_filesets sources_1]] {
    if {[get_property FILE_TYPE $f] eq "Block Designs"} { continue }
    if {[string match *_wrapper.vhd* $f]} { continue }
    puts "removing $f from the project (file not deleted)"
    remove_files -fileset sources_1 $f
}

puts "### 3. constraints"
foreach f [get_files -quiet -of_objects [get_filesets constrs_1]] {
    puts "removing $f from the project (file not deleted)"
    remove_files -fileset constrs_1 $f
}
add_files -fileset constrs_1 -norecurse $root/lab06/files/constraints/scopeFg.xdc

puts "### 4. block design"
set bdFile [lindex [get_files -filter {FILE_TYPE == "Block Designs"}] 0]
open_bd_design $bdFile
set bdName [get_property NAME [current_bd_design]]

delete_bd_objs [get_bd_cells -quiet enhancedPwm_AXI_0]
foreach p [get_bd_ports -quiet] {
    if {[string match *_ext_0 [get_property NAME $p]]} { delete_bd_objs $p }
}
set oldNet [get_bd_intf_nets -quiet -of_objects [get_bd_intf_pins axi_smc/M00_AXI]]
if {$oldNet ne ""} { delete_bd_objs $oldNet }

set vlnv [lindex [get_ipdefs -filter {NAME == scopeFg_ip}] 0]
puts "adding $vlnv"
create_bd_cell -type ip -vlnv $vlnv scopeFg_ip_0
set sAxi [get_bd_intf_pins -of_objects [get_bd_cells scopeFg_ip_0] -filter {MODE == Slave}]
connect_bd_intf_net [get_bd_intf_pins axi_smc/M00_AXI] $sAxi
set rst [lindex [get_bd_cells -filter {VLNV =~ *proc_sys_reset*}] 0]
connect_bd_net [get_bd_pins processing_system7_0/FCLK_CLK0] [get_bd_pins scopeFg_ip_0/s00_axi_aclk]
connect_bd_net [get_bd_pins $rst/peripheral_aresetn] [get_bd_pins scopeFg_ip_0/s00_axi_aresetn]

foreach p {an7606data an7606busy an7606convst an7606cs an7606rd an7606reset an7606od tmdsDataP tmdsDataN tmdsClkP tmdsClkN hdmiOen pwm1 pwm2} {
    make_bd_pins_external [get_bd_pins scopeFg_ip_0/$p]
}
set_property CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ {50} [get_bd_cells processing_system7_0]

assign_bd_address
foreach s [get_bd_addr_segs -quiet -of_objects [get_bd_addr_spaces processing_system7_0/Data]] {
    puts "address: $s offset [get_property OFFSET $s] range [get_property RANGE $s]"
}
puts "FCLK_CLK0 actual: [get_property CONFIG.PCW_ACT_FPGA0_PERIPHERAL_FREQMHZ [get_bd_cells processing_system7_0]] MHz"
puts "external ports: [lsort [get_bd_ports]]"
validate_bd_design
save_bd_design

puts "### 5. wrapper and bitstream run"
set w [make_wrapper -files $bdFile -top -force]
catch {add_files -norecurse $w}
set_property top ${bdName}_wrapper [current_fileset]
update_compile_order -fileset sources_1
generate_target all $bdFile
catch {reset_run synth_1}
launch_runs impl_1 -to_step write_bitstream -jobs 8
puts "### bitstream run started: watch Design Runs, then source export_lab06.tcl"
