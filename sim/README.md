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

The starter includes the Wally target. The DUT target depends on your core's ports and memory map. The Make commands were checked with a dry run. ELF compilation and HDL simulation were unavailable here.

## Monitor ROM simulation (Questa)

Source Wally's setup.sh first. From the repository root:

```
make -C sim monitor-batch
make -C sim monitor-gui
```

The dedicated bench boots the checked-in ROM at 0x1000 and drives real UART
8N1 pins. The default script checks the banner and four A5 bytes in RAM.
It waits for a prompt before each command. Batch mode logs to
`sim/build/monitor/batch.log` and returns failure on timeout or missing checks.
The GUI runs the same script and stops for waveform inspection.

Use `make -C sim monitor-batch UART_INPUT=tests/my_commands.txt CHECK=`
for custom one-line commands that return to the prompt. LOAD/MM/GO need a
more specialized interaction script; live keyboard input is not implemented.
Default timing is divisor 27, prescale 1, 16x oversampling (864 clocks/bit).
Override CYCLES_PER_BIT if needed. MAX_CYCLES controls the timeout.

The preparation script generates local config and uncore overrides under
build/monitor without editing the Wally checkout. It targets the current
parameterized CVW SoC interface; older checkouts may need compiler file-list
or port changes. Questa runtime verification has not been performed here.
