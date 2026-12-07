`timescale 1ns/1ps
module tb_monitor;
  import cvw::*;
  `include "config.vh"
  `include "parameter-defs.vh"
  logic clk = 0, reset_ext = 1, reset;
  logic rx = 1, tx;
  bit passed = 0;
  int cycles_per_bit = 864, max_cycles = 10000000;
  int prompts = 0;
  string line = "", command_file = "tests/monitor_commands.txt";
  bit saw_dump = 0, saw_test = 0, saw_banner = 0, check_scratchpad;
  always #5 clk = ~clk;
  logic [P.PA_BITS-1:0] ahb_addr;
  logic [P.AHBW-1:0] ahb_wdata, ext_rdata;
  logic [3:0] ahb_strb;
  logic [1:0] ahb_trans;
  logic ahb_ready, ahb_write, ahb_clk, ahb_reset_n;
  logic ext_select, ext_ready, ext_resp;
  bit saw_load_prompt, saw_return, check_external_sram;

  if (P.EXT_MEM_SUPPORTED) begin : external_sram
    logic [14:0] address;
    logic [7:0] q_in, q_out;
    logic drive, ce_n, oe_n, we_n;
    logic [7:0] memory [0:32767];
    wally_external_sram controller (
      .HCLK(ahb_clk), .HRESETn(ahb_reset_n), .HSEL(ext_select),
      .HREADY(ahb_ready), .HWRITE(ahb_write), .HTRANS(ahb_trans),
      .HADDR(ahb_addr[14:0]), .HWDATA(ahb_wdata), .HWSTRB(ahb_strb),
      .HRDATA(ext_rdata), .HREADYOUT(ext_ready), .HRESP(ext_resp),
      .sram_addr(address), .sram_dq_in(q_in), .sram_dq_out(q_out),
      .sram_dq_oe(drive), .sram_ce_n(ce_n), .sram_oe_n(oe_n), .sram_we_n(we_n)
    );
    assign q_in = !ce_n && !oe_n ? memory[address] : 8'hxx;
    always @(posedge ahb_clk)
      if (!ce_n && !we_n && drive) memory[address] <= q_out;
  end else begin
    assign {ext_rdata, ext_resp} = '0;
    assign ext_ready = 1'b1;
  end

  wallypipelinedsoc #(P) dut (
    .clk, .reset_ext, .reset, .HRDATAEXT(ext_rdata), .HREADYEXT(ext_ready),
    .HRESPEXT(ext_resp), .ExternalStall(1'b0),
    .GPIOIN('0), .UARTSin(rx), .UARTSout(tx), .SPIIn(1'b1), .SDCIn(1'b1),

    // Unused peripheral outputs
    .PWMGPIO(),
    .SDCCLK(),
    .SDCCS(),
    .SDCCmd(),
    .SPICLK(),
    .SPICS(),
    .SPIOut(),
    .GPIOEN(),
    .GPIOOUT(),
    .HREADY(ahb_ready),
    .HMASTLOCK(),
    .HTRANS(ahb_trans),
    .HPROT(),
    .HBURST(),
    .HSIZE(),
    .HWRITE(ahb_write),
    .HWSTRB(ahb_strb),
    .HWDATA(ahb_wdata),
    .HADDR(ahb_addr),
    .HRESETn(ahb_reset_n),
    .HCLK(ahb_clk),
    .HSELEXT(ext_select)
  );
  task automatic delay_bits(input int n);
    repeat (n) @(negedge clk);
  endtask
  task automatic send_byte(input byte unsigned c);
    @(negedge clk); rx = 0; delay_bits(cycles_per_bit);
    for (int i=0;i<8;i++) begin
      rx = c[i]; delay_bits(cycles_per_bit);
    end
    rx = 1; delay_bits(cycles_per_bit*2);
  endtask
  initial begin : receiver
    byte unsigned c;
    wait (!reset_ext); wait (tx === 1'b1);
    forever begin
      @(negedge tx);
      delay_bits(cycles_per_bit/2);
      if (tx === 1'b0) begin
        for (int i=0;i<8;i++) begin
          delay_bits(cycles_per_bit); c[i] = tx;
        end
        delay_bits(cycles_per_bit);
        if (tx !== 1'b1) $fatal(1,"UART framing error");
//        $write("%c",c);
        if (c == 10) begin
          if (line == "CV-Wally RV32E Monitor") saw_banner = 1;
          if (line == "Send S3/S7 records (8 data bytes max). Ctrl-C aborts.") saw_load_prompt = 1;
          if (line == "Returned 0000002A") saw_return = 1;
          if (line == "Load incomplete") $fatal(1, "External SRAM upload failed");
          if (line == "Scratchpad test passed") saw_test = 1;
          if (line == "Scratchpad test failed") $fatal(1, "Scratchpad test failed");
          if (line.len() == 57 && line.substr(0, 9) == "00001000  ") saw_dump = 1;
          line = "";
        end else if (c != 13) begin
          line = {line,c};
          if (line == "> ") begin prompts++; line = ""; end
        end
      end
    end
  end
  initial begin : stimulus
    int fd, count, target;
    string cmd;
    void'($value$plusargs("cycles_per_bit=%d",cycles_per_bit));
    void'($value$plusargs("max_cycles=%d",max_cycles));
    void'($value$plusargs("uart_input=%s",command_file));
    check_scratchpad = $test$plusargs("check_scratchpad");
    check_external_sram = $test$plusargs("check_external_sram");
    if (cycles_per_bit < 2 || max_cycles < 1) $fatal(1,"Invalid timing");
    repeat (10) @(negedge clk); reset_ext = 0;
    fork
      begin repeat(max_cycles) @(posedge clk); $fatal(1,"Monitor timeout"); end
    join_none
    wait(prompts >= 1);
    if (!saw_banner) $fatal(1,"Missing startup banner");
    fd = $fopen(command_file,"r");
    if (!fd) $fatal(1,"Cannot open %s",command_file);
    while ($fgets(cmd,fd)) begin
      count = cmd.len();
      while (count > 0 && (cmd[count-1] == 10 || cmd[count-1] == 13)) count--;
      if (count == 0) continue;
      target = prompts + 1;
      if (cmd.substr(0, count - 1) == "LOAD") saw_load_prompt = 0;
      for (int i=0;i<count;i++) send_byte(cmd[i]);
      send_byte(13);
      if (cmd.substr(0, count - 1) == "LOAD") wait(saw_load_prompt);
      else if (count < 2 || cmd.substr(0, 1) != "S3") wait(prompts >= target);
    end
    $fclose(fd);
    if (check_scratchpad && !saw_test) $fatal(1,"Missing scratchpad test result");
    if (check_scratchpad && !saw_dump) $fatal(1,"Missing 16-byte boot ROM dump");
    if (check_external_sram && !saw_return) $fatal(1, "Uploaded routine did not return 42");
    passed = 1;
    $display("\nMONITOR PASS");
    if ($test$plusargs("batch")) $finish;
    else $stop;
  end
endmodule
