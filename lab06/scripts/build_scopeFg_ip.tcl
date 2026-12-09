################################################################################
# build_scopeFg_ip.tcl - EENG 484 Lab 6
# Packages scopeFg_ip (AXI4-Lite slave) into EENG484/ip_repo/scopeFg_ip_1_0
# from the files in lab06/files/ip_hdl plus the Lab 4 IP cores.
# Run in the Vivado Tcl Console:  source <path>/build_scopeFg_ip.tcl
################################################################################
set root   C:/Users/maitr/Documents/EENG484
set hdl    $root/lab06/files/ip_hdl
set lab4ip $root/lab04/lab04.srcs/sources_1/ip
set ipdir  $root/ip_repo/scopeFg_ip_1_0
set work   $root/lab06/ip_build

if {[file exists $ipdir/component.xml]} {
    error "An IP already exists in $ipdir. Move that folder out of ip_repo first."
}
catch {close_project}

puts "### 1. build project"
create_project scopeFg_ip_build $work -part xc7z010clg400-1 -force
set_property target_language VHDL [current_project]
set_property ip_repo_paths [list $root/RD_hdmi_ip2020] [current_project]
update_ip_catalog -rebuild

puts "### 2. VHDL sources"
set srcs [concat [glob -directory $hdl *.vhd *.vhdl] [glob -directory $hdl/buildingBlocks *.vhd *.vhdl]]
add_files -norecurse $srcs
puts "added [llength $srcs] VHDL files"

puts "### 3. IP cores from Lab 4"
import_ip -files [list $lab4ip/clk_wiz_0/clk_wiz_0.xci $lab4ip/blk_mem_gen_0/blk_mem_gen_0.xci $lab4ip/hdmi_tx_0/hdmi_tx_0.xci]
catch {upgrade_ip [get_ips]}
# The clock now comes from FCLK_CLK0 (already on a BUFG), not from pin U18
set_property CONFIG.PRIM_SOURCE No_buffer [get_ips clk_wiz_0]
puts "clk_wiz_0: in [get_property CONFIG.PRIM_IN_FREQ [get_ips clk_wiz_0]] MHz, source [get_property CONFIG.PRIM_SOURCE [get_ips clk_wiz_0]], out1 [get_property CONFIG.CLKOUT1_REQUESTED_OUT_FREQ [get_ips clk_wiz_0]], out2 [get_property CONFIG.CLKOUT2_REQUESTED_OUT_FREQ [get_ips clk_wiz_0]]"

set_property top scopeFg_ip [current_fileset]
update_compile_order -fileset sources_1

puts "### 4. elaboration check"
synth_design -rtl -name rtl_check -top scopeFg_ip
close_design

puts "### 5. package"
ipx::package_project -root_dir $ipdir -vendor xilinx.com -library user -taxonomy /UserIP -import_files -set_current true
set core [ipx::current_core]
set_property display_name {scopeFg_ip_v1.0} $core
set_property description {EENG 484 Lab 6: oscilloscope and two-channel function generator, AXI4-Lite slave} $core
# Revision 2: 16384-sample capture buffer, Vmax/Vmin registers, 32-register map
set_property core_revision 2 $core

# Find the AXI interface and its clock/reset; drop any other inferred interface
set axi ""; set clkName ""; set rstName ""
foreach bi [ipx::get_bus_interfaces -of_objects $core] {
    if {[string match *aximm* [get_property bus_type_vlnv $bi]]} { set axi $bi }
}
if {$axi eq ""} { error "No AXI interface was inferred" }
set axiName [get_property name $axi]
foreach bi [ipx::get_bus_interfaces -of_objects $core] {
    set n [get_property name $bi]
    if {$n eq $axiName} { continue }
    set phys {}
    foreach pm [ipx::get_port_maps -of_objects $bi] { lappend phys [get_property physical_name $pm] }
    if {$phys eq "s00_axi_aclk"} {
        set clkName $n
    } elseif {$phys eq "s00_axi_aresetn"} {
        set rstName $n
    } else {
        puts "removing inferred interface $n ($phys)"
        ipx::remove_bus_interface $n $core
    }
}
if {$clkName eq ""} {
    ipx::add_bus_interface S00_AXI_CLK $core
    set bi [ipx::get_bus_interfaces S00_AXI_CLK -of_objects $core]
    set_property abstraction_type_vlnv xilinx.com:signal:clock_rtl:1.0 $bi
    set_property bus_type_vlnv xilinx.com:signal:clock:1.0 $bi
    set_property interface_mode slave $bi
    ipx::add_port_map CLK $bi
    set_property physical_name s00_axi_aclk [ipx::get_port_maps CLK -of_objects $bi]
    set clkName S00_AXI_CLK
}
if {$rstName eq ""} {
    ipx::add_bus_interface S00_AXI_RST $core
    set bi [ipx::get_bus_interfaces S00_AXI_RST -of_objects $core]
    set_property abstraction_type_vlnv xilinx.com:signal:reset_rtl:1.0 $bi
    set_property bus_type_vlnv xilinx.com:signal:reset:1.0 $bi
    set_property interface_mode slave $bi
    ipx::add_port_map RST $bi
    set_property physical_name s00_axi_aresetn [ipx::get_port_maps RST -of_objects $bi]
    set rstName S00_AXI_RST
}
set rbi [ipx::get_bus_interfaces $rstName -of_objects $core]
if {[llength [ipx::get_bus_parameters POLARITY -of_objects $rbi]] == 0} { ipx::add_bus_parameter POLARITY $rbi }
set_property value ACTIVE_LOW [ipx::get_bus_parameters POLARITY -of_objects $rbi]
catch {ipx::associate_bus_interfaces -busif $axiName -clock $clkName $core}
catch {ipx::associate_bus_interfaces -clock $clkName -reset $rstName $core}

# Register space the ARM sees (16 x 32-bit registers inside a 4 KB block)
if {[get_property slave_memory_map_ref $axi] eq ""} {
    if {[llength [ipx::get_memory_maps $axiName -of_objects $core]] == 0} { ipx::add_memory_map $axiName $core }
    set_property slave_memory_map_ref $axiName $axi
}
set mm [ipx::get_memory_maps [get_property slave_memory_map_ref $axi] -of_objects $core]
if {[llength [ipx::get_address_blocks -of_objects $mm]] == 0} {
    ipx::add_address_block ${axiName}_reg $mm
    set ab [ipx::get_address_blocks ${axiName}_reg -of_objects $mm]
    set_property range 4096 $ab
    set_property width 32 $ab
    set_property usage register $ab
}

puts "### interfaces"
foreach bi [ipx::get_bus_interfaces -of_objects $core] {
    puts "  [get_property name $bi]  [get_property bus_type_vlnv $bi]  [get_property interface_mode $bi]"
}
foreach ab [ipx::get_address_blocks -of_objects $mm] {
    puts "  memory map [get_property name $mm] block [get_property name $ab] range [get_property range $ab]"
}

ipx::create_xgui_files $core
ipx::update_checksums $core
ipx::check_integrity $core
ipx::save_core $core
close_project
puts "### DONE: scopeFg_ip packaged in $ipdir"
