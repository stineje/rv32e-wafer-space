// Chip core: CV-Wally RV32E + monitor ROM + scratchpad + external SRAM controller
module rv32e_soc_top (
  input  logic        clk,
  input  logic        reset_ext,
  input  logic        UARTSin,
  output logic        UARTSout,
  output logic [14:0] sram_addr,
  input  logic [7:0]  sram_dq_in,
  output logic [7:0]  sram_dq_out,
  output logic        sram_dq_oe, sram_ce_n, sram_oe_n, sram_we_n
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

  wally_external_sram ext_sram (
    .HCLK, .HRESETn, .HSEL(HSELEXT), .HREADY, .HWRITE, .HTRANS,
    .HADDR(HADDR[14:0]), .HWDATA, .HWSTRB,
    .HRDATA(HRDATAEXT), .HREADYOUT(HREADYEXT), .HRESP(HRESPEXT),
    .sram_addr, .sram_dq_in, .sram_dq_out,
    .sram_dq_oe, .sram_ce_n, .sram_oe_n, .sram_we_n
  );
endmodule
