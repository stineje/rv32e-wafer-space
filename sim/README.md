# RV32E simulation starter

Copy this `sim/` directory into the root of your RV32E repository. Keep your configured CORE-V Wally checkout separate. The `wsim` command uses that checkout's RTL, configuration, and simulation scripts. Your test ELF can live in your own repository.

From the RV32E repository root, in a shell where Wally and your RISC-V GNU toolchain are configured:

```sh
make -C sim run-wally
```

The default simulator is Questa. To use Verilator, run `make -C sim run-wally SIMULATOR=verilator`. To select different executables, pass `RISCV_CC=/path/to/riscv-gcc` or `WSIM=/path/to/cvw/bin/wsim`. The environment must point Wally at the same checkout as the launcher. To build only the ELF, run `make -C sim build`.

The test links at Wally's RV32E reset address, `0x80000000`. It puts 42 in x15, stores it to memory, loads it back, and writes 1 (pass) or 3 (fail) to the ELF's `tohost` symbol.

To run the same test on your core, add a bench under `sim/` that instantiates your top-level RTL and models its instruction and data memory. Load the test at your core's reset address and monitor its accepted store to `tohost`. Add a cycle timeout. If your memory map differs, use a separate linker script for your core with the same `tests/smoke.S`. The Wally target tests Wally, and the custom bench will test your hardware.

This starter was checked for file layout and Make command expansion. A RISC-V GNU assembler/linker, Wally, and an HDL simulator were unavailable for an end-to-end run.

[Wally RV32E configuration](https://github.com/openhwfoundation/cvw/blob/main/config/rv32e/config.vh) · [wsim launcher](https://github.com/openhwfoundation/cvw/blob/main/bin/wsim)
