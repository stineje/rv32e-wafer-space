# CV-Wally RV32E serial monitor ROM

The included `rtl/wally_monitor_rom.sv` embeds the monitor with UART divisor 27.
At the `>` prompt, type `HELP` or `?`. Commands are case-insensitive and
numbers are hexadecimal. Configure the terminal to send CR or CRLF.

| Command | Action |
| --- | --- |
| `MD addr [last]` | Dump bytes from ROM or application RAM. With no end address, display 16 bytes. |
| `MM addr` | Modify RAM one byte at a time. Enter advances, `.` exits. |
| `BF first last byte` | Fill an inclusive range of application RAM. |
| `LOAD [T]` | Receive S3 data and an S7 entry record over the terminal. Ctrl-C aborts. |
| `GO [addr]` | Jump to an aligned application entry. Reset returns to the monitor. |
| `CALL [addr]` | Call an RV32E/ILP32E routine that preserves the calling convention and returns with `ret`. |

Application bytes must fit in `0x80000000`–`0x80000BFF`. The upper 1 KiB
of the first 4 KiB of RAM holds the monitor stack. Called code shares that
stack, so routines that need substantial stack space should set up their own.
`GO` and `CALL` default to the last successfully loaded entry, or
`0x80000000` before a successful load.

## Load an application

Link an RV32E ELF into application RAM, then create an S-record file:

```sh
riscv64-unknown-elf-objcopy -O srec --srec-forceS3 app.elf app.srec
```

Enter `LOAD T`, wait for the send prompt, then send `app.srec` as plain
text. Use a small inter-line delay if the serial sender overruns the polling
receiver. The loader checks each record's checksum and bounds before writing
its bytes. Earlier valid records remain in RAM if a later record fails. Wait
for the entry address before entering `GO`. Use `CALL` for routines designed to
return to the monitor.

## Directory layout

- `firmware/` contains the C monitor, startup assembly, and linker script.
- `rtl/` contains the ready-to-use SystemVerilog ROM and its template.
- `tools/` contains the ROM generator.
- `build/` is created by Make for the ELF, binary, and regenerated HDL.

## Rebuild

Use GNU Make, Python 3, and a bare-metal RISC-V GCC that supports
`-march=rv32e -mabi=ilp32e`. The Makefile defaults to `riscv64-unknown-elf-gcc` and its matching binutils.

```sh
make
make size
make objdump
make UART_DIVISOR=54
make CROSS_COMPILE=riscv-none-elf-
```

Use `build/wally_monitor_rom.sv` after editing the firmware or changing the
divisor. Add only one copy of the module to the RTL source list. The build
also produces `build/monitor.elf`, `build/monitor.bin`, and the disassembly
in `build/monitor.objdump`. Use `make objdump` to generate just the disassembly
and its input ELF.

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
