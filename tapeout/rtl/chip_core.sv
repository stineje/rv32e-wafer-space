`default_nettype none
module chip_core #(
    parameter NUM_INPUT_PADS  = 12,
    parameter NUM_BIDIR_PADS  = 40,
    parameter NUM_ANALOG_PADS = 2
)(
    input  wire clk,
    input  wire rst_n,
    input  wire [NUM_INPUT_PADS-1:0]  input_in,
    output wire [NUM_INPUT_PADS-1:0]  input_pu,
    output wire [NUM_INPUT_PADS-1:0]  input_pd,
    input  wire [NUM_BIDIR_PADS-1:0]  bidir_in,
    output wire [NUM_BIDIR_PADS-1:0]  bidir_out,
    output wire [NUM_BIDIR_PADS-1:0]  bidir_oe,
    output wire [NUM_BIDIR_PADS-1:0]  bidir_cs,
    output wire [NUM_BIDIR_PADS-1:0]  bidir_sl,
    output wire [NUM_BIDIR_PADS-1:0]  bidir_ie,
    output wire [NUM_BIDIR_PADS-1:0]  bidir_pu,
    output wire [NUM_BIDIR_PADS-1:0]  bidir_pd,
    inout  wire [NUM_ANALOG_PADS-1:0] analog
);
    // Pin map: input[0]=UART RX; bidir[0]=UART TX, [15:1]=SRAM A[14:0],
    // [23:16]=SRAM DQ[7:0], [24]=CE#, [25]=OE#, [26]=WE#; [39:27] spare
    wire        uart_tx, dq_oe, ce_n, oe_n, we_n;
    wire [14:0] addr;
    wire [7:0]  dq_out;

    rv32e_soc_top soc (
        .clk(clk), .reset_ext(~rst_n),
        .UARTSin(input_in[0]), .UARTSout(uart_tx),
        .sram_addr(addr), .sram_dq_in(bidir_in[23:16]), .sram_dq_out(dq_out),
        .sram_dq_oe(dq_oe), .sram_ce_n(ce_n), .sram_oe_n(oe_n), .sram_we_n(we_n)
    );

    logic [NUM_BIDIR_PADS-1:0] out, oe;
    always_comb begin
        out = '0;             oe = '0;
        out[0]     = uart_tx; oe[0]     = 1'b1;
        out[15:1]  = addr;    oe[15:1]  = '1;
        out[23:16] = dq_out;  oe[23:16] = {8{dq_oe}};
        out[24] = ce_n; out[25] = oe_n; out[26] = we_n; oe[26:24] = '1;
    end
    assign bidir_out = out;
    assign bidir_oe  = oe;
    assign bidir_ie  = ~oe;
    assign bidir_cs  = '0;
    assign bidir_sl  = '0;
    assign bidir_pu  = '0;
    assign bidir_pd  = {{(NUM_BIDIR_PADS-27){1'b1}}, 27'b0};   // spare bidir: input + pull-down
    assign input_pu  = {{(NUM_INPUT_PADS-1){1'b0}}, 1'b1};     // UART RX idles high
    assign input_pd  = {{(NUM_INPUT_PADS-1){1'b1}}, 1'b0};     // spare inputs pulled down
endmodule
`default_nettype wire
