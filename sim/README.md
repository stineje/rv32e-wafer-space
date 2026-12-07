# Simulate an RV32E smoke test with Wally and Questa

This walkthrough builds a small RV32E program in `rv32e-wafer-space/sim/` and runs it on **Wally's RV32E core**. Once that baseline passes, use the same test program in a testbench for the wafer-space RTL.

## 1. Put the simulation files in your repo

Extract the starter ZIP and copy the whole `sim/` directory into the root of your RV32E checkout. Keep CORE-V Wally in a separate checkout. If you already have a `sim/` directory, merge the starter files into it.

```text
rv32e-wafer-space/
└── sim/
    ├── Makefile
    ├── README.md
    ├── link/wally-rv32e.ld
    └── tests/smoke.S
```

## 2. Set up Wally and check your tools

On your simulation machine, use a Bash shell. You need GNU Make, a RISC-V GNU compiler with RV32E support, a configured Wally checkout, and a licensed Questa installation. If Wally is new to this machine, follow its setup and toolchain instructions first. [CORE-V Wally setup](https://github.com/openhwfoundation/cvw#installation)

In the commands below, substitute the paths to your two checkouts. Run both `cd` commands in the same shell so the Wally environment carries over.

```bash
cd /path/to/cvw
source ./setup.sh
printf 'WALLY=%s\n' "$WALLY"
command -v make uv wsim riscv64-unknown-elf-gcc vsim
wsim --help
vsim -version

cd /path/to/rv32e-wafer-space
```

The `WALLY` path should point to the checkout you sourced. If your compiler uses a different prefix, pass `RISCV_CC=/path/to/your-riscv-gcc` to each Make command that builds an ELF.

## 3. Build the test program

From the root of `rv32e-wafer-space`, run:

```bash
make -C sim build
ls -l sim/build/smoke.elf
```

The Makefile builds for `-march=rv32e -mabi=ilp32e`. The linker script places the entry point at Wally's `0x80000000` reset address. The program uses `x15` to compute 42, stores and reloads that value, then writes `1` for pass or `3` for fail to the ELF's `tohost` symbol. [Wally RV32E configuration](https://github.com/openhwfoundation/cvw/blob/main/config/rv32e/config.vh)

## 4. Run the test in Questa

```bash
make -C sim run-wally
```

That target also builds the ELF if needed. To see the exact simulator invocation or run it directly from the repo root:

```bash
make -n -C sim run-wally
wsim rv32e "$PWD/sim/build/smoke.elf" --sim questa
```

Look for a success line for `smoke.elf` and the final summary `SUCCESS! All tests ran without failures.` The current Wally batch launcher checks for that summary and returns a failure status if it is missing. [wsim launcher](https://github.com/openhwfoundation/cvw/blob/main/bin/wsim) · [Wally testbench](https://github.com/openhwfoundation/cvw/blob/main/testbench/testbench.sv)

## 5. Open waveforms or switch simulators

To open Questa's GUI, run the following from the repo root. Inspect the instruction fetch address, the store and load of 42, and the final store to `tohost`.

```bash
wsim rv32e "$PWD/sim/build/smoke.elf" --sim questa --gui
```

If Verilator is installed and configured for Wally, run:

```bash
make -C sim run-wally SIMULATOR=verilator
```

## If the run stops early

| Symptom | What to check |
|---|---|
| `wsim` or `uv` is missing | Verify the Wally toolchain setup and source `setup.sh` in this shell. |
| GCC rejects `rv32e` or `ilp32e` | Set `RISCV_CC` to a RISC-V GNU compiler that supports RV32E. |
| Questa cannot start or check out a license | Check `vsim -version` and your site's Questa license configuration. |
| Wally halts without reporting a result | Check that the ELF is linked for Wally and still contains the `tohost` symbol. Run `riscv64-unknown-elf-readelf -h -s sim/build/smoke.elf` and look for entry point `0x80000000` and symbol `tohost`. |

## 6. Run the same test on your wafer-space core

1. Instantiate your RTL top in a bench under `sim/`. Connect clock, reset, and behavioral memory using your core's actual port names and timing.
2. Verify the core's reset PC and RAM range. If they differ from Wally's, add a linker script for your core and relink `tests/smoke.S`. Load the resulting program into the bench's instruction and data memory.
3. Check for an accepted store to the address of the ELF's `tohost` symbol. Assert pass for `1`, fail for `3`, and fail on a cycle timeout. Use the bus handshake if the core has one.
4. Give the new bench its own target, for example `make -C sim run-dut`. Keep `run-wally` for the reference run.

The starter includes the Wally smoke-test target. The dedicated monitor simulation below is a separate test of the monitor ROM and UART on Wally.

## 7. Monitor ROM simulation (Questa)

The dedicated `tb_monitor` testbench boots the checked-in monitor ROM at
`0x1000` and exercises the UART and 256-byte DFF scratchpad through the RV32E SoC. The preparation
script generates local configuration and uncore overrides in `sim/build/monitor/`
without modifying the external Wally checkout.

From the repository root, after sourcing Wally's `setup.sh`:

```bash
make -C sim monitor-batch
```

This runs Questa in command-line mode (`vsim -c`), without opening the GUI.
To inspect waveforms instead:

```bash
make -C sim monitor-gui
```

### Default regression

The file `sim/tests/monitor_commands.txt` contains:

```text
HELP
TEST
MD 1000
```

The testbench waits for the monitor prompt before sending each command using
8N1 UART signaling. It checks the startup banner, a successful scratchpad test, and a 16-byte ROM dump.
The expected output includes:

```text
CV-Wally RV32E Monitor
> HELP
...
> TEST
Scratchpad test passed
> MD 1000
00001000  ...
> 
MONITOR PASS
```

The batch transcript is saved in `sim/build/monitor/batch.log`. The batch Tcl
script checks the testbench's `passed` flag and should return exit status zero
on success and nonzero on failure. Check the shell status immediately after Make:

```bash
echo $?
```

### Configuration

| Make variable | Default | Purpose |
|---|---|---|
| `VSIM` | `vsim` | Questa executable |
| `UART_INPUT` | `tests/monitor_commands.txt` | Command file relative to `sim/` |
| `CYCLES_PER_BIT` | `864` | UART bit duration in clock cycles |
| `MAX_CYCLES` | `10000000` | Simulation timeout in clock cycles |
| `CHECK` | `+check_scratchpad` | Require the scratchpad test result and ROM dump |

The testbench clock period is 10 ns (100 MHz). At 864 clocks per UART bit,
the simulated baud rate is approximately 115,741 bits/s.

For a custom command file that returns to the monitor prompt:

```bash
make -C sim monitor-batch UART_INPUT=tests/my_commands.txt CHECK=
```

Live keyboard input is not implemented.

### Testbench compatibility and warning cleanup

The tested Wally SoC interface has 34 ports. Remove the obsolete `.TIMECLK(clk)`
connection from `tb/tb_monitor.sv` for this interface. Explicitly leave unused
peripheral and external AHB outputs open with named connections such as
`.PWMGPIO()` and `.HADDR()`. Preserve the existing input tie-offs and UART
connections. Check port directions when using a different Wally revision.

To avoid duplicate UART console output in the tested configuration, disable
`$write("%c",c);` in the testbench receiver while preserving its UART decoding,
banner detection, prompt counting, and scratchpad and ROM-dump checks.

The batch target currently uses `-voptargs=+acc` and `-onfinish stop` so the
Tcl script can inspect `sim:/tb_monitor/passed` after the testbench finishes.
Removing `+acc` may improve speed, but is not yet verified; restore it if the
flag is no longer visible. Retain full visibility for GUI debugging.

### Verified regression results

Questa 2024.3_5, Linux, December 2, 2026, after the port cleanup:

| Metric | Result |
|---|---|
| Compilation errors / warnings | 0 / 0 |
| Simulation errors / warnings | 0 / 1 |
| Simulated time | 42,287,730 ns (42.28773 ms) |
| Equivalent clock periods | 4,228,773 |
| Questa elapsed wall time | 37 s |
| Regression | PASS |

The remaining counted warning is `vopt-10587` due to `+acc`. The Siemens
license-variable migration notice is separate; consult the license administrator
before changing to `SALT_LICENSE_SERVER`. These timings describe simulation,
not measured silicon performance or instruction throughput.

### Cleaning generated files

If the local `sim/Makefile` does not yet contain a clean target, add:

```makefile
.PHONY: clean
clean:
	rm -rf build work
	rm -f transcript vsim.wlf
```

Then run `make -C sim clean` from the repository root. This removes generated
simulation files and the smoke-test ELF, but preserves the checked-in monitor ROM
and source files. Preserve any site-specific `modelsim.ini` configuration.

## External SRAM monitor regression (Questa)

From the repo root, after sourcing Wally's setup:

```sh
make -C sim external-sram-batch
make -C sim external-sram-gui
```

These target the optional external SRAM configuration. The testbench
connects the AHB-to-SRAM controller to a behavioral 32 KiB × 8 SRAM.
The command stream exercises the original UART monitor checks, then
uploads and calls a routine from `0x80008000`. The batch run requires
`Returned 0000002A` before reporting `MONITOR PASS`. The stock ELF smoke
test and the scratchpad-only monitor targets remain available.
