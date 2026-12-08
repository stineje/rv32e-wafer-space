# Standalone DC for chip_top = template padring + RV32E chip_core.
# Same flow as synth_chip_top.tcl; only the RTL list differs.
set top chip_top
set osu gf180mcu_osu_sc_gp12t3v3
set WALLY $::env(WALLY)
set BASE  $::env(BASE)

set target_library    [list db/${osu}_TT_25C.ccs.db]
set link_dbs          [glob db/gf180mcu_fd_io__*.db db/gf180mcu_fd_ip_sram__*.db db/gf180mcu_ws_ip__*.db]
set synthetic_library [list dw_foundation.sldb]
set link_library      "* $target_library $link_dbs $synthetic_library"
# BASE first: the verified monitor config.vh wins over config/rv32e
set search_path [list . rtl $BASE $WALLY/config/rv32e $WALLY/config/shared $WALLY/config]
set_host_options -max_cores 4
suppress_message {VER-130 VER-281 VER-173 VER-274 VER-209}

file mkdir WORK out
define_design_lib WORK -path ./WORK

proc collect {dir} {
  set r [glob -nocomplain -directory $dir *.sv]
  foreach d [glob -nocomplain -types d -directory $dir *] { set r [concat $r [collect $d]] }
  return $r
}
set cvw {}
foreach f [collect $WALLY/src] {
  if {[lsearch -exact {cvw.sv uncore.sv} [file tail $f]] < 0} { lappend cvw $f }
}
set files [concat [list $WALLY/src/cvw.sv] $cvw \
  [list $BASE/uncore.sv $BASE/wally_monitor_rom_external.sv $BASE/wally_monitor_scratchpad.sv \
        $BASE/wally_external_sram.sv rtl/rv32e_soc_top_ext.sv rtl/chip_core.sv rtl/chip_top.sv]]
puts "RTL files: [llength $files]"

set defines [list gf180mcu_xxx_ip_sram__sram512x8m8wm1=gf180mcu_fd_ip_sram__sram512x8m8wm1]
if {![analyze -format sverilog -lib WORK -define $defines $files]} { puts "Error: analyze failed"; exit 1 }
if {[catch {elaborate $top -lib WORK} rc] || $rc == 0 || [sizeof_collection [get_designs -quiet $top]] == 0} {
    puts "Error: elaborate failed"; exit 1
}
current_design $top
if {![link]} { puts "Error: link failed"; exit 1 }

source rtl/chip_top.sdc

set dont_use_cells {lshifup lshifdown}
foreach cell $dont_use_cells {
    set du [get_lib_cells -quiet */${osu}__${cell}]
    if {[sizeof_collection $du] == 0} { puts "Error: dont_use cell not found: ${osu}__${cell}"; exit 1 }
    set_dont_use $du
    puts "DONT_USE: ${osu}__${cell}"
}

set refs {gf180mcu_fd_io__* gf180mcu_fd_ip_sram__* gf180mcu_ws_ip__*}
set keep_count 0
set keep_pins ""
foreach ref $refs {
    set cells [get_cells -quiet -hierarchical -filter "ref_name=~$ref"]
    set n [sizeof_collection $cells]
    puts "dont_touch $ref: $n cells"
    if {$n > 0} {
        set_dont_touch $cells
        incr keep_count $n
        set keep_pins [add_to_collection $keep_pins [get_pins -quiet -of_objects $cells]]
    }
}
puts "PADRING_KEEP_BEFORE_COMPILE: $keep_count"
set pad_nets [remove_from_collection -intersect \
    [get_nets -quiet -of_objects [get_ports *]] [get_nets -quiet -of_objects $keep_pins]]
puts "PADRING_PORT_NETS: [sizeof_collection $pad_nets]"
set_dont_touch $pad_nets

compile_ultra

set keep_after 0
foreach ref $refs { incr keep_after [sizeof_collection [get_cells -quiet -hierarchical -filter "ref_name=~$ref"]] }
puts "PADRING_KEEP_AFTER_COMPILE: $keep_after"
if {$keep_after != $keep_count} { puts "Error: compile removed dont_touch cells"; exit 1 }

change_names -rules verilog -hierarchy
write_file -format verilog -hierarchy -output out/${top}.vg
write_sdc out/${top}.sdc
redirect out/${top}_timing.rpt { report_timing }
redirect out/${top}_area.rpt   { report_area }
redirect out/${top}_qor.rpt    { report_qor }
redirect out/${top}_check.rpt  { check_design }
puts "STANDALONE_SYNTH_DONE"
quit
