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
  wallypipelinedsoc #(P) dut (
    .clk, .reset_ext, .reset, .HRDATAEXT('0), .HREADYEXT(1'b1),
    .HRESPEXT(1'b0), .ExternalStall(1'b0), 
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
    .HREADY(),
    .HMASTLOCK(),
    .HTRANS(),
    .HPROT(),
    .HBURST(),
    .HSIZE(),
    .HWRITE(),
    .HWSTRB(),
    .HWDATA(),
    .HADDR(),
    .HRESETn(),
    .HCLK(),
    .HSELEXT()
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
      for (int i=0;i<count;i++) send_byte(cmd[i]);
      send_byte(13);
      wait(prompts >= target);
    end
    $fclose(fd);
    if (check_scratchpad && !saw_test) $fatal(1,"Missing scratchpad test result");
    if (check_scratchpad && !saw_dump) $fatal(1,"Missing 16-byte boot ROM dump");
    passed = 1;
    $display("\nMONITOR PASS");
    if ($test$plusargs("batch")) $finish;
    else $stop;
  end
endmodule
