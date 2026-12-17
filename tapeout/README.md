# CV-Wally RV32E Wafer.space tapeout

This directory archives the `chip_top` design for the Wafer.space GF180MCU
(`gf180mcuD`) 0.5×1 slot. The archived place-and-route job is `rv32e_half_20261216b`.
The die is 1936 × 5122 µm and the clock constraint is 40 ns (25 MHz).

The chip integrates the CV-Wally RV32E core, a UART monitor in boot ROM, a
256-byte on-chip flip-flop scratchpad, and an interface for a 32 KiB × 8
off-chip asynchronous SRAM. Program uploads require an external SRAM device.

![chip_top](precheck/render/chip_top_preview.png)

## Directory layout

| Path | Contents |
| --- | --- |
| [gds/](gds/) | Filled layout, `chip_top.gds.gz`, and SHA-256 files for the compressed and uncompressed layout. |
| [rtl/](rtl/) | Pad wrapper, chip core and pin mapping, RV32E SoC wrapper, Wally configuration and uncore override, ROM, scratchpad, SRAM controller, and input SDC. |
| [firmware/](firmware/) and [tools/](tools/) | Monitor source, startup assembly, linker script, and binary-to-SystemVerilog ROM generator. |
| [build/external-sram/](build/external-sram/) | Archived monitor binary and generated ROM HDL. |
| [synth/](synth/) | Design Compiler script, archived gate-level netlist, input SDC, and exported SDC. |
| [pnr/](pnr/) | OpenROAD job log, job SDC, and reports covering timing, clocks, area, power, and design checks. |
| [precheck/](precheck/) | Seal-ring and fill script, raw and filled checksums, density log and KLayout report database, and Wafer.space precheck log. |
| [versions/](versions/) | Recorded source revisions, UART settings, job name, tool release, and PDK revision. |

## Verify the archived layout

Run from the repository root. On systems with GNU Coreutils, `sha256sum`
can be used in place of `shasum -a 256`.

```sh
(cd tapeout && shasum -a 256 -c SHA256SUMS)
(cd tapeout/gds && shasum -a 256 -c chip_top.gds.gz.sha256)
gzip -dc tapeout/gds/chip_top.gds.gz | shasum -a 256
```

Compare the last digest with [chip_top.gds.sha256](gds/chip_top.gds.sha256)
and [filled.sha256](precheck/filled.sha256). That digest also appears as
the input hash in [precheck183.log](precheck/precheck183.log).
[raw.sha256](precheck/raw.sha256) records the earlier, unfilled P&R export.

## Boot and UART

| Address | Function |
| --- | --- |
| `0x00001000`–`0x00001FFF` | Boot ROM. Reset starts at `0x00001000`. |
| `0x10000000`–`0x10000007` | UART registers. |
| `0x80000000`–`0x800000FF` | DFF scratchpad. The test word is at `0x80000000` and the stack starts at `0x80000100`. |
| `0x80008000`–`0x8000FFFF` | External SRAM window for instruction fetches and data. |

At 25 MHz, use 19200 baud, 8N1, local echo off, and CR or CRLF. The archived
ROM uses UART divisor 41 with prescale 1 (1312 clock cycles per bit).
At the `>` prompt, try `HELP`, `TEST`, and `MD 1000`. With SRAM attached,
use `LOAD` to send S3 data and an S7 entry address, then use `GO` or `CALL`.
See the [repository README](../README.md#optional-off-chip-sram-for-program-uploads)
for application linking and S-record preparation.

In [chip_core.sv](rtl/chip_core.sv), input pad index 0 is UART RX and
bidirectional pad index 0 is UART TX. Bidirectional indices 1–15 carry
SRAM A[14:0], 16–23 carry DQ[7:0], and 24–26 carry CE#, OE#, and WE#,
respectively. These are RTL pad indices. The controller defaults to eight
access cycles. Check read, write, and bus turnaround timing against the
actual SRAM and board delays.

## Rebuild the monitor ROM

Use GNU Make, Python 3, and bare-metal RISC-V GCC and binutils with
`rv32e`/`ilp32e` support. The Makefile defaults to the
`riscv64-unknown-elf-` tool prefix. Run from the repository root with
a fresh output directory so the archived artifacts remain available.

```sh
make -C tapeout external-sram BUILD=build-repro UART_DIVISOR=41
cmp tapeout/build-repro/external-sram/monitor.bin tapeout/build/external-sram/monitor.bin
cmp tapeout/build-repro/external-sram/wally_monitor_rom.sv tapeout/rtl/wally_monitor_rom_external.sv
```

The target emits the ELF, binary, disassembly, and ROM HDL. The archived
binary is 3040 bytes. The synthesis script reads
`rtl/wally_monitor_rom_external.sv`. To synthesize a changed firmware
image, use the regenerated HDL in place of that source in your synthesis
work directory. The default Makefile build uses divisor 27 and disables
external SRAM support in the firmware.

The [simulation guide](../sim/README.md) documents the repository-level
Questa external-SRAM regression, which uploads a routine and checks that it
returns 42. [versions.txt](versions/versions.txt) records a simulation pass
at 25 MHz with divisor 41.

## Synthesis, routing, and layout preparation

1. **Synthesis.** Use Synopsys Design Compiler and a compatible CV-Wally
   checkout (recorded revision `c78e9d24a`). In a synthesis work directory
   with the archived `rtl/` tree and a populated `db/`, point `WALLY` at
   the CV-Wally checkout and `BASE` at the archived RTL directory. The Tcl
   script expects the GF180 OSU 3.3 V standard-cell database, GF180 I/O,
   SRAM and Wafer.space IP databases, and DesignWare. With those inputs,
   run `dc_shell -f /path/to/tapeout/synth/synth_chip_top_rv32e.tcl`.
   The script writes `out/chip_top.vg`, `out/chip_top.sdc`, and timing,
   area, QoR, and design-check reports.
2. **Place and route.** The recorded SiliconCompiler flow imports the
   synthesized design and runs OpenROAD 26Q2, then exports GDS with KLayout
   0.30.7. See [pnr_versions.txt](versions/pnr_versions.txt) for the pad-ring,
   DC plugin, and PDK revisions, and [pnr_rv32e_half_20261216b.log](pnr/pnr_rv32e_half_20261216b.log) for
   the recorded stages. A rerun requires the external pad-ring and plugin
   workspaces, technology libraries, and job configuration.
   Set `PADRING_RUNNER` to the absolute path of the external
   `run_chip_top.py` when using `pnr/run_gpl_notiming.py`.
3. **Seal ring, fill, and density.** With the raw P&R GDS at
   `../raw/chip_top.gds`, relative to the script directory, and the local
   Podman image `localhost/wafer-space-precheck:1.8.2-verified` available,
   run `bash tapeout/precheck/finalize.sh` from the repository root.
   The script adds the seal ring and fill, and runs the density deck.
   It writes `filled.gds`, logs, and checksums next to the script.
   Set `FINALIZE_IMAGE` to use an equivalent local image containing
   the recorded seal-ring and fill PDK revision.
   For the broader precheck, set `PDK_DIR` to the installed PDK revision
   `354ca965b3ea7bc881dc849e27f00d1e1d7a2376`, containing `gf180mcuD`.
   Copy `run_precheck.sh` or `run_precheck_cob.sh` into a separate
   working directory containing `filled.gds`, then run the selected
   script with Bash. The archived results are recorded in
   `precheck183.log` and `precheck183_cob.log`.

## Archived check results

- The [density run](precheck/density.log) reports zero violations. The
  [Wafer.space precheck](precheck/precheck183.log) reports successful
  completion, with zero violations in the KLayout DRC run.
- The archived P&R reports show setup worst slack of 0.00 ns and hold
  worst slack of +0.173818 ns, with zero reported setup and hold violations
  and zero total negative slack. The asynchronous UART RX path from
  `input_PAD[0]` to the first UART input synchronizer register is constrained
  as a false path in [chip_top_pnr.sdc](pnr/chip_top_pnr.sdc).
  The [hold violation report](pnr/reports/timing/hold.failing.rpt)
  reports no failing paths.
  The [P&R summary](pnr/pnr_rv32e_half_20261216b.log) still reports 29 unconstrained
  endpoints in the final view. The final metrics also report 50 overdriven
  nets and 1001 STA-1650 SPEF annotation warnings.
  Review these timing results independently of the layout precheck.
