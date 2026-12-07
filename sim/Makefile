RISCV_CC ?= riscv64-unknown-elf-gcc
WSIM ?= wsim
SIMULATOR ?= questa
ELF := build/smoke.elf

.PHONY: build run-wally
build: $(ELF)

$(ELF): tests/smoke.S link/wally-rv32e.ld
	mkdir -p build
	$(RISCV_CC) -march=rv32e -mabi=ilp32e -nostdlib -nostartfiles \
	    -Wl,--no-relax,-T,link/wally-rv32e.ld -o "$@" "$<"

run-wally: $(ELF)
	"$(WSIM)" rv32e "$(abspath $(ELF))" --sim "$(SIMULATOR)"

EXTERNAL_SRAM ?= 0
export WALLY EXTERNAL_SRAM
VSIM ?= vsim
UART_INPUT ?= tests/monitor_commands.txt
CYCLES_PER_BIT ?= 864
MAX_CYCLES ?= 10000000
CHECK ?= +check_scratchpad
.PHONY: monitor-build monitor-batch monitor-gui
monitor-build:
	@test -n "$(WALLY)" || { echo 'Source Wally setup.sh first'; exit 1; }
	python3 questa/prepare.py "$(WALLY)" "$(EXTERNAL_SRAM)"
	"$(VSIM)" -c -do questa/compile.do

monitor-batch: monitor-build
	"$(VSIM)" -c -voptargs=+acc -onfinish stop work.tb_monitor +batch +uart_input=$(UART_INPUT) +cycles_per_bit=$(CYCLES_PER_BIT) +max_cycles=$(MAX_CYCLES) $(CHECK) -l build/monitor/batch.log -do questa/run_batch.do

monitor-gui: monitor-build
	"$(VSIM)" -gui -voptargs=+acc -onfinish stop work.tb_monitor +uart_input=$(UART_INPUT) +cycles_per_bit=$(CYCLES_PER_BIT) +max_cycles=$(MAX_CYCLES) $(CHECK) -do 'add wave sim:/tb_monitor/clk sim:/tb_monitor/reset sim:/tb_monitor/rx sim:/tb_monitor/tx; run -all'

.PHONY: clean

clean:
	rm -rf build work
	rm -f transcript vsim.wlf modelsim.ini

.PHONY: external-sram-batch external-sram-gui
external-sram-batch external-sram-gui:
	$(MAKE) monitor-$(@:external-sram-%=%) EXTERNAL_SRAM=1 \
	    UART_INPUT=tests/external_sram_commands.txt CHECK="+check_scratchpad +check_external_sram"
