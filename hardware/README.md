# RV32E silicon bring-up carrier

Open `rv32e-carrier.kicad_sch` in KiCad 9 or later. Copy this `hardware/` directory into the repository and keep the symbol library and symbol table beside the schematic.

## Draft circuit

- **U1** uses the signal mapping from `tapeout/rtl/chip_core.sv`. Its pin numbers starting at 101 are temporary. The footprint is blank.
- **U2** is the 32 KiB × 8 AS6C62256-55PCN in a 28-pin DIP. The address, data, chip enable, output enable, and write enable nets follow the tapeout controller. The SRAM rail is drawn as 3.3 V. [Alliance Memory datasheet](https://www.alliancememory.com/wp-content/uploads/pdf/AS6C62256.pdf)
- **J1** is a three-wire header for a USB-to-UART adapter with 3.3 V logic and its own USB connector. Wire adapter TX to J1.1, adapter RX to J1.2, and adapter ground to J1.3. The connector carries no USB power. For optional activity LEDs, use a USB-UART adapter that provides them, such as the CP2102N Friend. [CP2102N Friend pinout](https://learn.adafruit.com/adafruit-cp2102n-cp2104-friend-usb-to-serial-converter/pinouts)
- **J2** brings in separate SRAM and SoC supply nets with a common ground. Confirm compatible I/O levels before attaching the clock source, SRAM, and UART adapter. **J3** accepts a 25 MHz CMOS clock from an external source. **SW1** asserts active-low reset. **D1** shows power on the SRAM rail.

## Apply the package pinout

1. Fill in the physical package column in `soc-pad-map.csv` from the confirmed bond diagram or carrier drawing.
2. Update the pin numbers of the placeholder symbol in `RV32E.kicad_sym`, keeping their logical signal names. Add all package power and ground pins. Refresh U1 from the library and verify each net against the package diagram.
3. Assign the confirmed package footprint and finish the power connections and decoupling. Check signal levels, power sequencing, and SRAM timing before layout. Run KiCad ERC after the real power pins and sources are defined.

## First silicon test

At 25 MHz, use a serial terminal set to **19200 baud, 8N1**, local echo off, with CR or CRLF. Press reset, wait for the monitor prompt, and run `HELP`, `TEST`, and `MD 1000`. Replay `sim/tests/external_sram_commands.txt`; the final `CALL` should report `Returned 0000002A`.
