// Tapeout SoC with FPGA BRAM in the external-memory window.
module rv32e_soc_bram (
  input  logic clk, reset_ext, UARTSin,
  output logic UARTSout
);
  import cvw::*;
  `include "config.vh"
  `include "parameter-defs.vh"
  logic reset, HCLK, HRESETn, HREADY, HWRITE, HSELEXT, HREADYEXT, HRESPEXT;
  logic [1:0]            HTRANS;
  logic [P.PA_BITS-1:0]  HADDR;
  logic [P.AHBW-1:0]     HWDATA, HRDATAEXT;
  logic [P.XLEN/8-1:0]   HWSTRB;

  wallypipelinedsoc #(P) soc (
    .clk, .reset_ext, .reset,
    .HRDATAEXT, .HREADYEXT, .HRESPEXT, .HSELEXT,
    .ExternalStall(1'b0),
    .HCLK, .HRESETn, .HADDR, .HWDATA, .HWSTRB, .HWRITE,
    .HSIZE(), .HBURST(), .HPROT(), .HTRANS, .HMASTLOCK(), .HREADY,
    .GPIOIN('0), .GPIOOUT(), .GPIOEN(),
    .UARTSin, .UARTSout,
    .SPIIn(1'b1), .SPIOut(), .SPICS(), .SPICLK(),
    .SDCIn(1'b1), .SDCCmd(), .SDCCS(), .SDCCLK(),
    .PWMGPIO()
  );

  ahb_bram32k ext_bram (
    .HCLK, .HRESETn, .HSEL(HSELEXT), .HREADY, .HWRITE, .HTRANS,
    .word_address(HADDR[14:2]), .HWDATA, .HWSTRB,
    .HRDATA(HRDATAEXT), .HREADYOUT(HREADYEXT), .HRESP(HRESPEXT)
  );
endmodule
