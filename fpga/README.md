# RV32E on Arty A7-100T

This Vivado build uses the archived RV32E SoC and its 25 MHz monitor ROM. An AHB BRAM slave supplies 32 KiB at `0x80008000–0x8000FFFF`. The boot ROM, UART, and 256-byte scratchpad retain the tapeout address map. The build stages an FPGA configuration with the flip-flop register file enabled.

## Build and program

Place this `fpga/` directory beside `tapeout/` in the `rv32e-wafer-space` repository. On a Vivado host with Artix-7 support, run these two commands from the repository root. They are the commands that built the bitstream on `avatar`:

```sh
git -C /home/jstine/cvw worktree add --detach /home/jstine/cvw-tapeout c78e9d24a
make -C fpga WALLY=/home/jstine/cvw-tapeout
```

Create the worktree once and reuse it for subsequent builds. Adjust the two checkout paths for your host.

Check `fpga/build/utilization.rpt` for block RAM and `fpga/build/timing.rpt` for setup and hold timing. In Vivado Hardware Manager, program `fpga/build/arty_a7_100t_rv32e.bit`.

The XDC targets the A7-100T Rev. D/E. The design uses the 100 MHz oscillator, BTN0 for reset, and the onboard USB-UART bridge. The CPU runs at 25 MHz. [Digilent Arty A7-100 master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-100-Master.xdc)

### If Git reports `invalid reference: c78e9d24a`

On `avatar`, the commit was initially absent locally even though `git pull` reported that the checkout was up to date. The following fetch made the commit available:

```sh
git -C /home/jstine/cvw fetch https://github.com/openhwfoundation/cvw.git main
git -C /home/jstine/cvw rev-parse --verify 'c78e9d24a^{commit}'
```

The fetch updated `FETCH_HEAD` before reporting a `cover-float` submodule error. The verification command still resolved the commit to `c78e9d24a5eb6e825d63a83e1f2e94560d632db1`. Once Git resolves the commit, run the two build commands above.

## Verified build on avatar

Vivado **2023.2** on Linux completed synthesis, placement, routing, and bitstream generation on December 9, 2026. The routed design met its specified timing constraints at **25 MHz**.

| Timing metric | Result |
| --- | ---: |
| Worst setup slack (WNS) | +12.850 ns |
| Worst hold slack (WHS) | +0.122 ns |
| Failing setup and hold endpoints | 0 |
| Unconstrained internal endpoints | 0 |

The timing report shows a `RAMB36E1` block RAM primitive. Bitstream generation finished with 22 warnings, zero critical warnings, and zero errors. The log included a warning about reset on a register driving a block RAM pin. The report lists missing I/O delays for the asynchronous reset button and UART pins. Board-level UART results are still pending.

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
