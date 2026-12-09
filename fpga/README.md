# RV32E on Arty A7-100T

This Vivado build uses the archived RV32E SoC and its 25 MHz monitor ROM. An AHB BRAM slave supplies 32 KiB at `0x80008000–0x8000FFFF`. The boot ROM, UART, and 256-byte scratchpad retain the tapeout address map. The build stages an FPGA configuration with the flip-flop register file enabled.

## Build and program

1. Place this `fpga/` directory beside `tapeout/` in the extracted `rv32e-wafer-space` repository.
2. On a Vivado host with Artix-7 support, point `WALLY` to a CVW checkout at revision `c78e9d24a` and run from the repository root.

   ```sh
   make -C fpga WALLY=/path/to/cvw
   ```

3. Check `fpga/build/utilization.rpt` for block RAM and `fpga/build/timing.rpt` for setup and hold timing. Use Vivado Hardware Manager to program `fpga/build/arty_a7_100t_rv32e.bit`.

The XDC targets the A7-100T Rev. D/E. The design uses the 100 MHz oscillator, BTN0 for reset, and the onboard USB-UART bridge. The CPU runs at 25 MHz. [Digilent Arty A7-100 master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-100-Master.xdc)

## UART smoke test

Open the USB serial port at 19200 baud, 8N1, with local echo and flow control off. Set line endings to CR or CRLF. Press BTN0 and wait for the monitor prompt.

Run `HELP`, `TEST`, and `MD 1000`. Then enter `LOAD`, send the two S-records, wait for the monitor prompt, and enter `CALL`.

```text
LOAD
S30D800080001305A0026780000051
S70580008000FA
CALL
```

Expect `Returned 0000002A`. The test uses the same upload sequence as `sim/tests/external_sram_commands.txt`. To exercise the tapeout SRAM controller separately, run `make -C sim external-sram-batch` on the Questa host.
