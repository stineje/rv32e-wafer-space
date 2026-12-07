// RV32 AHB subordinate for asynchronous 32 KiB x 8 SRAM.
// The SoC decodes 0x80008000–0x8000FFFF. The pad wrapper owns DQ tri-state.
module wally_external_sram #(
    parameter integer ACCESS_CYCLES = 8
) (
    input  logic        HCLK, HRESETn, HSEL, HREADY, HWRITE,
    input  logic [1:0]  HTRANS,
    input  logic [14:0] HADDR,
    input  logic [31:0] HWDATA,
    input  logic [3:0]  HWSTRB,
    output logic [31:0] HRDATA,
    output logic        HREADYOUT, HRESP,
    output logic [14:0] sram_addr,
    input  logic [7:0]  sram_dq_in,
    output logic [7:0]  sram_dq_out,
    output logic        sram_dq_oe, sram_ce_n, sram_oe_n, sram_we_n
);
    typedef enum logic [2:0] {IDLE, CAPTURE, SETUP, ACCESS, HOLD, DONE} state_t;
    state_t state;
    localparam integer COUNT_BITS = ACCESS_CYCLES > 1 ? $clog2(ACCESS_CYCLES) : 1;
    logic [COUNT_BITS-1:0] count;
    logic [12:0] word_addr;
    logic [1:0] lane;
    logic writing;
    logic [31:0] write_data;
    logic [3:0] strobes;
    logic active_lane;

    assign HREADYOUT = state == IDLE || state == DONE;
    assign HRESP = 1'b0;
    assign sram_addr = {word_addr, lane};
    assign sram_dq_out = write_data[8*lane +: 8];
    assign active_lane = !writing || strobes[lane];
    assign sram_dq_oe = writing && active_lane &&
                        (state == SETUP || state == ACCESS || state == HOLD);
    assign sram_ce_n = !(active_lane && state == ACCESS);
    assign sram_oe_n = sram_ce_n || writing;
    assign sram_we_n = sram_ce_n || !writing;

    always_ff @(posedge HCLK or negedge HRESETn) begin
        if (!HRESETn) begin
            state <= IDLE;
            count <= '0;
            word_addr <= '0;
            lane <= '0;
            writing <= 0;
            write_data <= '0;
            strobes <= '0;
            HRDATA <= '0;
        end else case (state)
            IDLE, DONE: if (HREADY) begin
                state <= IDLE;
                if (HSEL && HTRANS[1]) begin
                    word_addr <= HADDR[14:2];
                    lane <= 0;
                    writing <= HWRITE;
                    state <= HWRITE ? CAPTURE : SETUP;
                end
            end
            CAPTURE: begin
                // AHB write data and strobes belong to the stalled data phase.
                write_data <= HWDATA;
                strobes <= HWSTRB;
                state <= SETUP;
            end
            SETUP: begin
                count <= COUNT_BITS'(ACCESS_CYCLES - 1);
                state <= active_lane ? ACCESS : HOLD;
            end
            ACCESS: if (count == 0) begin
                if (!writing) HRDATA[8*lane +: 8] <= sram_dq_in;
                state <= HOLD;
            end else count <= count - 1'b1;
            HOLD: begin
                lane <= lane + 1'b1;
                state <= lane == 3 ? DONE : SETUP;
            end
            default: state <= IDLE;
        endcase
    end
endmodule
