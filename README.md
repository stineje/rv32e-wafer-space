# CV-Wally RV32E serial monitor ROM

A BUFFALO-style monitor inspired by the Motorola 68HC11. Built by James
Stine, Maryam Shahangian, and Landon Burleson at the University of
Nebraska-Lincoln. The included `rtl/wally_monitor_rom.sv` embeds the
monitor with UART divisor 27.
At the `>` prompt, type `HELP` or `?`. Commands are case-insensitive and
numbers are hexadecimal. Configure the terminal to send CR or CRLF.

| Command | Action |
| --- | --- |
| `MD addr [last]` | Dump ROM bytes. With no end address, display 16 bytes. |
| `TEST` | Write and read two complementary patterns at `0x80000000`. |

This build uses a 256-byte flip-flop scratchpad at
`0x80000000`–`0x800000FF`. The lowest word is reserved for `TEST`; the
upper 252 bytes are for the stack, initialized at `0x80000100`.
The scratchpad contents are unspecified at reset. UART program loading
and execution are omitted in this small-memory build.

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

Keep the AHB bus enabled and provide a 256-byte external decode window
for the scratchpad at `0x80000000`.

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

### 4. Connect the AHB scratchpad

Add `rtl/wally_monitor_scratchpad.sv` to the synthesis and simulation source
lists. In the RV32E configuration, route the 32-bit AHB RAM slot to this
module in place of the stock RAM, using the decoder select for the 256-byte
window. Map the Wally RAM base to `0x80000000` and its inclusive range mask
to `0xFF` if this checkout uses base/range parameters. Disable any other
memory mapping that overlaps this window.

Connect `HCLK`, `HRESETn`, bus `HREADY`, `HTRANS`, `HWRITE`, `HSIZE`,
`HADDR[7:0]`, and `HWDATA[31:0]`. Connect `HSEL` to the decoded RAM select.
Route `HRDATA`, `HREADYOUT`, and `HRESP` into the RAM slot of the uncore
response mux. The module uses AHB address-phase control and data-phase
write data; it assumes aligned byte, halfword, or word transfers with the
write data in the addressed byte lanes.

### 5. Check boot and the console

For a Wally UART that uses a prescale of `2^UART_PRESCALE` and 16×
oversampling, start with the nearest integer to
`PCLK / (baud × 16 × 2^UART_PRESCALE)`. For example, with a 100 MHz PCLK,
prescale 1, and 115200 baud, use divisor 27. Route UART TX and RX through
the board's serial bridge and use 8N1, local echo off, and CR or CRLF.

1. In simulation, check that the first fetch is at `0x00001000` and that
   the UART sends the startup banner and `>`. A testbench that holds RX
   high can check startup output. To enter commands, drive RX with the
   matching serial timing.
2. After reset, type `HELP`, `TEST`, and `MD 1000`. Expect the command
   list, a passing scratchpad test, and 16 ROM bytes, respectively.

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
constraints. For first bring-up, use the internal scratchpad. This design needs no DDR or SD interface.
The `arty-a7` target here generates the ROM and firmware artifacts.
Bitstream generation requires the RV32E board integration in Vivado.

## Silicon

Use the same `wally_monitor_rom` interface and address map with the
RV32E Wally SoC. Build with `make UART_DIVISOR=<integer>` using the planned
silicon UART clock and prescale. Add `build/wally_monitor_rom.sv` to the
synthesis source list. The ROM contents are HDL constants, so the
synthesis flow can implement them as logic. If your flow uses a ROM macro,
preserve the AHB data-phase timing and use the little-endian words from
`build/monitor.bin`. Include the scratchpad RTL and connect UART TX and RX through the pad ring. A ROM image with
fixed contents should be verified against the firmware before tapeout.

The firmware and generated ROM were built with GCC 15.2. The target
checkout, RTL simulation, and silicon area remain to be verified.

## Scratchpad simulation

Run `make sim` with Icarus Verilog installed. This standalone testbench
checks the DFF scratchpad's first and last words, pipelined transfers,
byte and halfword write enables, and a stalled write. It runs without a
RISC-V toolchain. Use the wafer-space SoC testbench for CPU boot and the
UART console checks above.

## Existing Wally simulations

See [the simulation guide](sim/README.md). The reference ELF smoke test
still uses Wally's stock RV32E configuration. The Questa monitor targets
substitute the boot ROM and DFF scratchpad in an isolated uncore override.
With a compatible Wally checkout and Questa installed, source Wally's
setup and run `make -C sim monitor-batch` or `make -C sim monitor-gui`.

## Optional off-chip SRAM for program uploads

The external-memory variant retains boot ROM at `0x00001000` and the
256-byte DFF scratchpad at `0x80000000`. It maps a 32 KiB × 8 asynchronous
SRAM at `0x80008000`–`0x8000FFFF` for both instruction fetches and data.
The scratchpad-only ROM remains the default.

Run `make external-sram` to rebuild the SRAM-enabled ROM. In your hardware
source list, use `build/external-sram/wally_monitor_rom.sv` or the checked-in
`rtl/wally_monitor_rom_external.sv`, with one ROM module in the build. Enable
`EXT_MEM_SUPPORTED`, set `EXT_MEM_BASE` to `0x80008000` and
`EXT_MEM_RANGE` to `0x7FFF`. Keep the RV32E instruction and data paths
uncached for this monitor. The Questa preparation script applies the
external-memory map for the corresponding simulation targets.

Connect `rtl/wally_external_sram.sv` to the SoC's external AHB port:

| Controller signal | SoC connection |
| --- | --- |
| `HCLK, HRESETn, HREADY, HTRANS, HWRITE, HWDATA, HWSTRB` | Same-named AHB signals |
| `HSEL`, `HADDR` | `HSELEXT`, `HADDR[14:0]` |
| `HRDATA`, `HREADYOUT`, `HRESP` | `HRDATAEXT`, `HREADYEXT`, `HRESPEXT` |

At the pad wrapper, route SRAM address and active-low CE, OE and WE to
the package pads. Connect the eight bidirectional DQ pads to the
controller's separate input, output and output-enable signals. Choose
`ACCESS_CYCLES` against the actual SRAM part, bus clock, pad and PCB delays.
Verify read setup, write pulse and hold timing, and DQ turnaround at
your I/O voltage before tapeout. The included simulation model checks
functional accesses and uses idealized SRAM timing.

Link an RV32E/ILP32E application into the external SRAM window with a
four-byte-aligned entry. Use an application startup routine to initialize
its own writable state and stack for `GO`. A small routine that preserves
the RV32E calling convention and returns with `ret` can use `CALL`. Set up
space for its own stack if needed, since `CALL` initially shares the
monitor's scratchpad stack. Leave room in the SRAM layout for any
application stack or data.

Generate an S-record file using eight payload bytes per S3 record:

```sh
riscv64-unknown-elf-objcopy -O srec --srec-forceS3 --srec-len=8 app.elf app.srec
```

The loader accepts S3 data and the S7 entry record. GNU objcopy can emit
header and count records as well; filter the file to S3 and S7 lines before
sending it:

```sh
awk '/^S[37]/' app.srec > upload.srec
```

Enter `LOAD` at the UART prompt and send `upload.srec` as text after the
monitor requests it. After the monitor prints the entry address, enter
`GO` or `CALL`. A bad record aborts the load and clears the default entry;
earlier validated writes stay in SRAM. Restart `LOAD` and resend the file.

With Wally and Questa configured, run `make -C sim external-sram-batch` or
`make -C sim external-sram-gui`. The regression uploads an eight-byte
routine, calls it from SRAM, and expects it to return 42.
