onerror {quit -code 1}
set w $::env(WALLY)
set out build/monitor
if {[file exists $out/work]} {file delete -force $out/work}
vlib $out/work
if {![file exists modelsim.ini]} {vmap -c}
vmap work $out/work
proc collect {dir} {
    set result [glob -nocomplain -directory $dir *.sv]
    foreach d [glob -nocomplain -types d -directory $dir *] {set result [concat $result [collect $d]]}
    return $result
}
set files [collect $w/src]
set pkg [lsearch -all -inline -glob $files */cvw.sv]
if {[llength $pkg] != 1} {error "Cannot uniquely locate cvw.sv"}
set rtl {}
foreach f $files {if {[file tail $f] ni {cvw.sv uncore.sv wally_monitor_rom.sv wally_monitor_scratchpad.sv wally_external_sram.sv wally_monitor_rom_external.sv}} {lappend rtl $f}}
set inc [list +incdir+$out +incdir+$w/config/rv32e +incdir+$w/config/shared +incdir+$w/config +incdir+$w/testbench]
set rom ../rtl/wally_monitor_rom.sv
if {$::env(EXTERNAL_SRAM) eq "1"} {set rom ../rtl/wally_monitor_rom_external.sv}
vlog -sv {*}$inc {*}$pkg {*}$rtl $out/uncore.sv $rom ../rtl/wally_monitor_scratchpad.sv ../rtl/wally_external_sram.sv tb/tb_monitor.sv
quit -code 0
