// Single-port 32 KiB BRAM. Wally supplies write data and strobes in the data phase.
module ahb_bram32k (
  input  logic        HCLK, HRESETn, HSEL, HREADY, HWRITE,
  input  logic [1:0]  HTRANS,
  input  logic [12:0] word_address,
  input  logic [31:0] HWDATA,
  input  logic [3:0]  HWSTRB,
  output logic [31:0] HRDATA,
  output logic        HREADYOUT, HRESP
);
  typedef enum logic [1:0] {IDLE, ACCESS, COMPLETE} state_t;
  state_t state;
  logic write_transfer;
  logic [12:0] address;
  (* ram_style = "block" *) logic [31:0] memory [0:8191];

  assign HREADYOUT = state != ACCESS;
  assign HRESP = 1'b0;

  always_ff @(posedge HCLK or negedge HRESETn) begin
    if (!HRESETn) begin
      state <= IDLE;
      write_transfer <= 1'b0;
      address <= '0;
    end else if (state == ACCESS) begin
      state <= COMPLETE;
    end else if (HREADY) begin
      // Accept a new address as the previous transfer completes.
      if (HSEL && HTRANS[1]) begin
        address <= word_address;
        write_transfer <= HWRITE;
        state <= ACCESS;
      end else begin
        state <= IDLE;
      end
    end
  end

  // Keep reset off the array and the read-data register for BRAM inference.
  always_ff @(posedge HCLK) begin
    if (HRESETn && state == ACCESS) begin
      if (write_transfer) begin
        for (int lane = 0; lane < 4; lane++) begin
          if (HWSTRB[lane])
            memory[address][8*lane +: 8] <= HWDATA[8*lane +: 8];
        end
      end else begin
        HRDATA <= memory[address];
      end
    end
  end
endmodule
