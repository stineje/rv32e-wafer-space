CROSS_COMPILE ?= riscv64-unknown-elf-
PYTHON ?= python3
UART_DIVISOR ?= 27
EXTERNAL_SRAM ?= 0
ARTY_UART_DIVISOR ?= 65

CC = $(CROSS_COMPILE)gcc
OBJCOPY = $(CROSS_COMPILE)objcopy
OBJDUMP = $(CROSS_COMPILE)objdump
SIZE = $(CROSS_COMPILE)size

BUILD := build
ELF := $(BUILD)/monitor.elf
BIN := $(BUILD)/monitor.bin
ROM := $(BUILD)/wally_monitor_rom.sv
DISASSEMBLY := $(BUILD)/monitor.objdump

.PHONY: all arty-a7 size objdump clean FORCE
all: $(ROM) $(DISASSEMBLY)

# Wally Arty A7 at 20 MHz, UART_PRESCALE=1, terminal at 9600 baud.
arty-a7:
	$(MAKE) BUILD=$(BUILD)/arty-a7 UART_DIVISOR=$(ARTY_UART_DIVISOR) all

$(BUILD):
	mkdir -p $@

# Recompile the small image so command-line divisor and tool changes apply.
FORCE:

$(ELF): firmware/start.S firmware/monitor.c firmware/rom.ld Makefile FORCE | $(BUILD)
	$(PYTHON) -c 'import sys; n = int(sys.argv[1], 0); sys.exit(0 if 1 <= n <= 65535 else "UART_DIVISOR must be 1–65535")' "$(UART_DIVISOR)"
	$(CC) -march=rv32e -mabi=ilp32e -mno-relax -msmall-data-limit=0 \
	    -Os -fstack-usage -ffreestanding -DEXTERNAL_SRAM=$(EXTERNAL_SRAM) -nostdlib -DUART_DIVISOR=$(UART_DIVISOR) \
	    -Wl,-T,firmware/rom.ld firmware/start.S firmware/monitor.c -o $@

$(BIN): $(ELF) FORCE
	$(OBJCOPY) -O binary $< $@

$(ROM): $(BIN) rtl/wally_monitor_rom.sv.in tools/make_rom.py FORCE
	$(PYTHON) tools/make_rom.py $(BIN) rtl/wally_monitor_rom.sv.in $@

size: $(BIN)
	$(SIZE) -A $(ELF)
	wc -c $(BIN)

objdump: $(DISASSEMBLY)
	@printf 'Wrote %s\n' "$(DISASSEMBLY)"

$(DISASSEMBLY): $(ELF) FORCE
	$(OBJDUMP) -d $< > $@

clean:
	rm -rf $(BUILD)

.PHONY: external-sram
external-sram:
	$(MAKE) BUILD=$(BUILD)/external-sram EXTERNAL_SRAM=1 all
