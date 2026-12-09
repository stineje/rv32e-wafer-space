# Run from the project root with WALLY set to the pinned CVW checkout.
if {![info exists ::env(WALLY)] || $::env(WALLY) eq ""} {
    error "Set WALLY to the CVW checkout at revision c78e9d24a."
}

set fpga [file dirname [file normalize [info script]]]
set wally [file normalize $::env(WALLY)]
set archived [file join $fpga .. tapeout rtl]
set output [file join $fpga build]
set config_dir [file join $output config]
set part xc7a100tcsg324-1
set top arty_a7_100t_top

set archived_sources [list uncore.sv wally_monitor_rom_external.sv wally_monitor_scratchpad.sv]
foreach name [concat config.vh $archived_sources] {
    set path [file join $archived $name]
    if {![file isfile $path]} {
        error "Missing $path. Install fpga/ beside tapeout/ in the rv32e-wafer-space repository."
    }
}
set package_file [file join $wally src cvw.sv]
if {![file isfile $package_file]} {
    error "Could not find the CVW package at $package_file."
}
set revision [exec git -C $wally rev-parse --short=9 HEAD]
if {![string match c78e9d24a* $revision]} {
    error "The archived SoC uses CVW c78e9d24a. WALLY currently points to $revision."
}

file mkdir $config_dir
set input [open [file join $archived config.vh] r]
set config [read $input]
close $input
# The ASIC config uses a latch register file. Select the flip-flop variant on FPGA.
if {[regsub -all {(LATCH_BASED_REGISTERFILE[[:space:]]*=[[:space:]]*)1([[:space:]]*;)} $config {\10\2} config] != 1} {
    error "Could not locate the archived latch register-file setting."
}
set generated_config [open [file join $config_dir config.vh] w]
puts -nonewline $generated_config $config
close $generated_config

proc collect_sv {directory} {
    set files [glob -nocomplain -types f -directory $directory *.sv]
    foreach child [glob -nocomplain -types d -directory $directory *] {
        lappend files {*}[collect_sv $child]
    }
    return $files
}

set excluded [concat {cvw.sv wally_monitor_rom.sv wally_external_sram.sv} $archived_sources]
set sources [list $package_file]
foreach path [lsort [collect_sv [file join $wally src]]] {
    if {[file tail $path] ni $excluded} {
        lappend sources $path
    }
}
foreach name $archived_sources {
    lappend sources [file join $archived $name]
}
foreach name {ahb_bram32k.sv rv32e_soc_bram.sv arty_a7_100t_top.sv} {
    lappend sources [file join $fpga rtl $name]
}

set include_dirs [list $config_dir [file join $wally config rv32e] \
    [file join $wally config shared] [file join $wally config]]
read_verilog -sv $sources
read_xdc [file join $fpga constraints arty_a7_100t.xdc]
synth_design -top $top -part $part -include_dirs $include_dirs
if {[llength [get_cells -hierarchical -quiet -filter {REF_NAME =~ RAMB*}]] == 0} {
    error "No block RAM primitives were inferred."
}
opt_design
place_design
route_design
report_utilization -file [file join $output utilization.rpt]
report_timing_summary -report_unconstrained -file [file join $output timing.rpt]
write_bitstream -force [file join $output arty_a7_100t_rv32e.bit]
