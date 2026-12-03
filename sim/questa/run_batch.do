onerror {quit -code 1}
run -all
if {[examine -radix decimal sim:/tb_monitor/passed] != 1} {quit -code 1}
quit -code 0
