# RV32E silicon bring-up carrier

Open `rv32e-carrier.kicad_sch` in KiCad 9 or later. Copy this `hardware/` directory into the repository and keep the symbol library and symbol table beside the schematic.

## Draft circuit

- **U1** uses the signal mapping from `tapeout/rtl/chip_core.sv`. Its pin numbers starting at 101 are temporary. The footprint is blank.
- **U2** is the 32 KiB × 8 AS6C62256-55PCN in a 28-pin DIP. The address, data, chip enable, output enable, and write enable nets follow the tapeout controller. The SRAM rail is drawn as 3.3 V. [Alliance Memory datasheet](https://www.alliancememory.com/wp-content/uploads/pdf/AS6C62256.pdf)
- **J4 and U3** provide onboard USB-C to UART. The GCT USB4105-GF-A receptacle has 5.1 kΩ pull-downs on both CC pins. The USBLC6-2SC6 protects D+ and D−, and the FT231XS is powered from USB VBUS. The FTDI's local 3.3 V output supplies its VCCIO and TX/RX LEDs. USB VBUS does not supply the SoC or SRAM. [GCT connector drawing](https://gct.co/files/drawings/usb4105.pdf) · [FT231X datasheet](https://www.ftdichip.com/wp-content/uploads/2025/06/DS_FT231X.pdf)
- **JP1 and JP2** connect the FTDI TX/RX to the SoC. Leave both shunts off for independent power-up. Close both only after confirming 3.3 V UART compatibility and powering both sides. Open both before using an external adapter or powering either side down to avoid driving an unpowered device.
- **J1** is the fallback UART header. With JP1 and JP2 open, wire adapter TX to J1.1, adapter RX to J1.2, and adapter ground to J1.3. The header carries no power.
- **J2** brings in separate SRAM and SoC supply nets with a common ground. Confirm compatible I/O levels before attaching the clock source, SRAM, and UART adapter. **J3** accepts a 25 MHz CMOS clock from an external source. **SW1** asserts active-low reset. **D1** shows power on the SRAM rail.

## Apply the package pinout

1. Fill in the physical package column in `soc-pad-map.csv` from the confirmed bond diagram or carrier drawing.
2. Update the pin numbers of the placeholder symbol in `RV32E.kicad_sym`, keeping their logical signal names. Add all package power and ground pins. Refresh U1 from the library and verify each net against the package diagram.
3. Assign the confirmed package footprint and finish the power connections and decoupling. Check signal levels, power sequencing, and SRAM timing before layout. If the board must support arbitrary USB insertion and removal while the UART jumpers are fitted, review powered-off isolation for both UART directions once the SoC I/O specification is available. Run KiCad ERC after the real power pins and sources are defined.

## First silicon test

At 25 MHz, use a serial terminal set to **19200 baud, 8N1**, local echo off, with CR or CRLF. Press reset, wait for the monitor prompt, and run `HELP`, `TEST`, and `MD 1000`. Replay `sim/tests/external_sram_commands.txt`; the final `CALL` should report `Returned 0000002A`.
