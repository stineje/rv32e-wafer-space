// 256-byte RV32 AHB-Lite scratchpad. Decode 0x80000000–0x800000FF externally.
module wally_monitor_scratchpad (
    input  logic        HCLK,
    input  logic        HRESETn,
    input  logic        HSEL,
    input  logic        HREADY,
    input  logic [1:0]  HTRANS,
    input  logic        HWRITE,
    input  logic [2:0]  HSIZE,
    input  logic [7:0]  HADDR,
    input  logic [31:0] HWDATA,
    output logic [31:0] HRDATA,
    output wire         HREADYOUT,
    output wire         HRESP
);
    logic [5:0] word_index;
    logic [3:0] address_mask, write_mask;
    wire [31:0] words [0:63];

    // Supported Wally transfers are aligned byte, halfword and word accesses.
    always_comb begin
        case (HSIZE)
            3'd0: address_mask = 4'b0001 << HADDR[1:0];
            3'd1: address_mask = 4'b0011 << {HADDR[1], 1'b0};
            3'd2: address_mask = 4'b1111;
            default: address_mask = '0;
        endcase
    end

    // Latch address and control for the following AHB data phase.
    always_ff @(posedge HCLK or negedge HRESETn) begin
        if (!HRESETn) begin
            word_index <= '0;
            write_mask <= '0;
        end else if (HREADY) begin
            write_mask <= '0;
            if (HSEL && HTRANS[1]) begin
                word_index <= HADDR[7:2];
                if (HWRITE) write_mask <= address_mask;
            end
        end
    end

    for (genvar word = 0; word < 64; word++) begin : gen_word
        localparam logic [5:0] WORD_INDEX = 6'(word);
        logic [31:0] data;
        for (genvar lane = 0; lane < 4; lane++) begin : gen_byte
            always_ff @(posedge HCLK) begin
                if (HRESETn && HREADY && word_index == WORD_INDEX && write_mask[lane])
                    data[8*lane +: 8] <= HWDATA[8*lane +: 8];
            end
        end
        assign words[word] = data;
    end

    assign HRDATA = words[word_index];
    assign HREADYOUT = 1'b1;
    assign HRESP = 1'b0;
endmodule
