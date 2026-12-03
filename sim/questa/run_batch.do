onerror {quit -f -code 1}
onbreak {resume}

run -all

if {[examine -radix unsigned sim:/tb_monitor/passed] == 1} {
    quit -f -code 0
} else {
    quit -f -code 1
}
