# CV-Wally RV32E serial monitor ROM

The included `rtl/wally_monitor_rom.sv` embeds the monitor with UART divisor 27.
Type `?` for help or `v` for the version at the `wally>` prompt.

## Directory layout

- `firmware/` contains the C monitor, startup assembly, and linker script.
- `rtl/` contains the ready-to-use SystemVerilog ROM and its template.
- `tools/` contains the ROM generator.
- `build/` is created by Make for the ELF, binary, and regenerated HDL.

## Rebuild

Use GNU Make, Python 3, and a bare-metal RISC-V GCC that supports
`-march=rv32e -mabi=ilp32e`. The default tool prefix is `riscv-none-elf-`.

```sh
make
make size
make CROSS_COMPILE=riscv64-unknown-elf- UART_DIVISOR=54
```

Use `build/wally_monitor_rom.sv` after editing the firmware or changing the
divisor. Add only one copy of the module to the RTL source list. The build
also produces `build/monitor.elf` and `build/monitor.bin`.

## Connect to CV-Wally

In the RV32E configuration, enable `BOOTROM_SUPPORTED` and `UART_SUPPORTED`,
and set `RESET_VECTOR` and `BOOTROM_BASE` to `64'h00001000`. Use the 4 KiB
ROM range and map at least 4 KiB of writable RAM at `0x80000000`. Startup
sets the stack pointer to `0x80001000`.

In the RV32E build's boot ROM branch of `src/uncore/uncore.sv`, replace
the existing boot ROM instance with the following.

```systemverilog
wally_monitor_rom bootrom (
    .HCLK,
    .HRESETn,
    .HSELRom   (HSELBootRom),
    .HADDR     (HADDR[11:0]),
    .HREADY,
    .HTRANS,
    .HREADRom  (HREADBootRom),
    .HRESPRom  (HRESPBootRom),
    .HREADYRom (HREADYBootRom)
);
```

Set `UART_DIVISOR` for your UART clock, Wally's UART prescale, and your
terminal's baud rate. Connect UART TX/RX and use 8 data bits, no parity,
one stop bit, and local echo off.
