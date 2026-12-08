# Constraints for chip_top (wafer.space template) with the pad ring.
# Structure follows the template's librelane/chip_top.sdc. The three IO
# values below are assumptions for a generic board; set them for the real one.

set clk_period     40.0   ;# ns, 25 MHz (template CLOCK_PERIOD)
set io_delay_pct   20.0   ;# % of the period spent outside the chip
set pad_transition 0.5    ;# ns at the bond pad (pad cells are characterized for 0.08-1.0)
set pad_load       5.0    ;# pF driven by an output pad

# Clock enters through the clock pad; define it on the pad output.
create_clock -name clk -period $clk_period [get_pins clk_pad/Y]

set io_delay [expr {$clk_period * $io_delay_pct / 100.0}]
set bidir_ports [get_ports {bidir_PAD[*]}]
set input_ports [get_ports {rst_n_PAD input_PAD[*]}]

set_input_delay  -min 0         -clock clk $bidir_ports
set_input_delay  -max $io_delay -clock clk $bidir_ports
set_output_delay $io_delay      -clock clk $bidir_ports
set_input_delay  -min 0         -clock clk $input_ports
set_input_delay  -max $io_delay -clock clk $input_ports

set_input_transition $pad_transition [get_ports {clk_PAD rst_n_PAD input_PAD[*] bidir_PAD[*]}]
set_load $pad_load $bidir_ports
