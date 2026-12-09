module arty_a7_100t_top (
  input  wire clk100, reset_button, uart_rx,
  output wire uart_tx
);
  wire input_clock, feedback, buffered_feedback, clock25, cpu_clock, locked;
  wire reset_request = reset_button | ~locked;
  (* ASYNC_REG = "TRUE" *) logic [2:0] reset_pipe = '1;

  IBUF clock_input (.I(clk100), .O(input_clock));
  // 100 MHz * 10 / 40 = 25 MHz, with a 1 GHz MMCM VCO.
  MMCME2_BASE #(
    .CLKIN1_PERIOD(10.0),
    .DIVCLK_DIVIDE(1),
    .CLKFBOUT_MULT_F(10.0),
    .CLKOUT0_DIVIDE_F(40.0)
  ) clock_manager (
    .CLKIN1(input_clock), .CLKFBIN(buffered_feedback),
    .CLKFBOUT(feedback), .CLKOUT0(clock25), .LOCKED(locked),
    .PWRDWN(1'b0), .RST(1'b0)
  );
  BUFG feedback_buffer (.I(feedback), .O(buffered_feedback));
  BUFG output_buffer (.I(clock25), .O(cpu_clock));

  always_ff @(posedge cpu_clock or posedge reset_request) begin
    if (reset_request) reset_pipe <= '1;
    else               reset_pipe <= {reset_pipe[1:0], 1'b0};
  end

  rv32e_soc_bram soc (
    .clk(cpu_clock), .reset_ext(reset_pipe[2]),
    .UARTSin(uart_rx), .UARTSout(uart_tx)
  );
endmodule
