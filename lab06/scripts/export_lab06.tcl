# export_lab06.tcl - run after impl_1 finishes: timing check + .xsa for Vitis
set root C:/Users/maitr/Documents/EENG484
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} { error "impl_1 is not finished: [get_property STATUS [get_runs impl_1]]" }
open_run impl_1
report_timing_summary -max_paths 5 -file $root/lab06/timing_summary.txt
puts "WNS = [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]] ns"
write_hw_platform -fixed -include_bit -force -file $root/lab06/lab06_wrapper.xsa
puts "### exported $root/lab06/lab06_wrapper.xsa"
