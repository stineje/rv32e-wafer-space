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
