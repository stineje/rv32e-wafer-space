# CV-Wally RV32E serial monitor ROM

A BUFFALO-style monitor inspired by the Motorola 68HC11. Built by James
Stine, Maryam Shahangian, and Landon Burleson at the University of
Nebraska-Lincoln. The included `rtl/wally_monitor_rom.sv` embeds the
monitor with UART divisor 27.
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

## Connect to CV-Wally RV32E

### 1. Select the ROM image

Use the checked-in `rtl/wally_monitor_rom.sv` to try the default firmware.
For a different UART divisor or changes to `monitor.c`, run
`make UART_DIVISOR=<divisor>` with the actual integer divisor substituted,
then use `build/wally_monitor_rom.sv`.

Copy the selected file to `src/uncore/wally_monitor_rom.sv` in your Wally
checkout. If your simulator or FPGA project uses an explicit RTL file list,
add that path. Include one copy of the module in the build.

### 2. Configure the boot address and UART

Start with Wally's RV32E configuration in `config/rv32e/config.vh`. If your
checkout supports named variants, copy it to a separate configuration such
as `config/rv32e_monitor/config.vh` and select that variant in your build.
Use the following settings.

| Config setting | Value |
| --- | --- |
| `RESET_VECTOR` | `64'h00001000` |
| `BOOTROM_SUPPORTED` | `1` |
| `BOOTROM_BASE` | `64'h00001000` |
| `BOOTROM_RANGE` | `64'h00000FFF` |
| `BOOTROM_PRELOAD` | `0` |
| `UART_SUPPORTED` | `1` |
| `UART_BASE` | `64'h10000000` |

Keep the AHB bus enabled and make sure there are at least 4 KiB of
physically backed writable RAM at `0x80000000`. Startup sets the stack
pointer to `0x80001000` and uses RAM below that address. If your Wally
revision sizes its backing array separately from the address decoder,
check both.

### 3. Connect the AHB ROM

In `src/uncore/uncore.sv`, use this instance in place of `rom_ahb` for
the monitor configuration's boot ROM branch. Keep the existing boot ROM
address decode and response mux. The port names below match Wally checkouts
with `HSELBootRom` and `HREADBootRom` signals in the uncore.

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

The ROM is 32 bits wide. For a shared uncore used by other configurations,
select this instance only for the RV32E monitor build and keep the stock
ROM path for other builds. If a testbench loads ROM through a hierarchical
reference to the original `rom_ahb` memory, keep that path available for
the tests that use it.

### 4. Check boot and the console

For a Wally UART that uses a prescale of `2^UART_PRESCALE` and 16×
oversampling, start with the nearest integer to
`PCLK / (baud × 16 × 2^UART_PRESCALE)`. For example, with a 100 MHz PCLK,
prescale 1, and 115200 baud, use divisor 27. Route UART TX and RX through
the board's serial bridge and use 8N1, local echo off, and CR or CRLF.

1. In simulation, check that the first fetch is at `0x00001000` and that
   the UART sends the startup banner and `>`. A testbench that holds RX
   high can check startup output. To enter commands, drive RX with the
   matching serial timing.
2. After reset, type `HELP`. Then enter `BF 80000000 80000003 A5` followed
   by `MD 80000000 80000003`. The dump should show four `A5` bytes.

## Arty A7-100T

The [Wally Arty A7 generator](https://github.com/openhwfoundation/cvw/blob/main/fpga/generator/Makefile)
selects `xc7a100tcsg324-1` and a 20 MHz system clock. With an RV32E
configuration that uses `UART_PRESCALE = 1` and feeds PCLK from that
system clock, build the monitor and set the serial terminal to 9600 baud.

```sh
make arty-a7
```

Use `build/arty-a7/wally_monitor_rom.sv` for the board build. This target
also produces the Arty ELF, binary, and objdump in the same directory.
Use `make arty-a7 ARTY_UART_DIVISOR=<integer>` for a different UART clock
or prescale. The default divisor is 65, which gives about 9615 baud.

Wally's stock Arty target uses the
[RV64GC-derived FPGA configuration](https://github.com/openhwfoundation/cvw/blob/main/config/derivlist.txt).
For the RV32E monitor, use an Arty top level that instantiates the
RV32E-configured Wally SoC and reuses the board clock, reset, and USB-UART
constraints. For first bring-up, use internal RAM for the monitor stack
and application region. This design needs no DDR or SD interface.
The `arty-a7` target here generates the ROM and firmware artifacts.
Bitstream generation requires the RV32E board integration in Vivado.

## Silicon

Use the same `wally_monitor_rom` interface and address map with the
RV32E Wally SoC. Build with `make UART_DIVISOR=<integer>` using the planned
silicon UART clock and prescale. Add `build/wally_monitor_rom.sv` to the
synthesis source list. The ROM contents are HDL constants, so the
synthesis flow can implement them as logic. If your flow uses a ROM macro,
preserve the AHB data-phase timing and use the little-endian words from
`build/monitor.bin`. Back the stack and application region with SRAM
and connect UART TX and RX through the chip's pad ring. A ROM image with
fixed contents should be verified against the firmware before tapeout.

The firmware build and generated ROM are checked. Full Wally simulation
and FPGA bring-up depend on the target checkout and board.
