// CV-Wally RV32E monitor boot ROM, mapped at 0x00001000 by Wally's decoder.
// Firmware: GCC 15.2, -Os, -march=rv32e -mabi=ilp32e.
// Startup sets SP to 0x80001000 and passes the build-time UART divisor.
module wally_monitor_rom (
    input  logic        HCLK,
    input  logic        HRESETn,
    input  logic        HSELRom,
    input  logic [11:0] HADDR,
    input  logic        HREADY,
    input  logic [1:0]  HTRANS,
    output logic [31:0] HREADRom,
    output wire         HRESPRom,
    output wire         HREADYRom
);
    logic [9:0] word_index;

    // Capture the address phase. The output serves the following data phase.
    // The uncore mux uses its delayed ROM select to route this data.
    always_ff @(posedge HCLK or negedge HRESETn) begin
        if (!HRESETn)
            word_index <= '0;
        else if (HREADY && HSELRom && HTRANS[1])
            word_index <= HADDR[11:2];
    end

    assign HRESPRom = 1'b0;  // OKAY for reads in the mapped ROM region
    assign HREADYRom = 1'b1;

    // Full aligned word, including for byte loads of strings. Wally's LSU
    // picks the addressed byte lane from this word.
    always_comb begin
        case (word_index)
            10'd0: HREADRom = 32'h80000117;
            10'd1: HREADRom = 32'h00010113;
            10'd2: HREADRom = 32'h01b00513;
            10'd3: HREADRom = 32'h00000097;
            10'd4: HREADRom = 32'h038080e7;
            10'd5: HREADRom = 32'h0000006f;
            10'd6: HREADRom = 32'h10000637;
            10'd7: HREADRom = 32'h00560793;
            10'd8: HREADRom = 32'h00054683;
            10'd9: HREADRom = 32'h00069463;
            10'd10: HREADRom = 32'h00008067;
            10'd11: HREADRom = 32'h00150513;
            10'd12: HREADRom = 32'h0007c703;
            10'd13: HREADRom = 32'h02077713;
            10'd14: HREADRom = 32'hfe070ce3;
            10'd15: HREADRom = 32'h00d60023;
            10'd16: HREADRom = 32'hfe1ff06f;
            10'd17: HREADRom = 32'hff810113;
            10'd18: HREADRom = 32'h10000737;
            10'd19: HREADRom = 32'h00112223;
            10'd20: HREADRom = 32'h00812023;
            10'd21: HREADRom = 32'h000700a3;
            10'd22: HREADRom = 32'hf8000693;
            10'd23: HREADRom = 32'h00d701a3;
            10'd24: HREADRom = 32'h00a70023;
            10'd25: HREADRom = 32'h00855513;
            10'd26: HREADRom = 32'h00a700a3;
            10'd27: HREADRom = 32'h00070793;
            10'd28: HREADRom = 32'h00001537;
            10'd29: HREADRom = 32'h00300713;
            10'd30: HREADRom = 32'h00e781a3;
            10'd31: HREADRom = 32'h12450513;
            10'd32: HREADRom = 32'h00000097;
            10'd33: HREADRom = 32'hf98080e7;
            10'd34: HREADRom = 32'h00001537;
            10'd35: HREADRom = 32'h14c50513;
            10'd36: HREADRom = 32'h00000097;
            10'd37: HREADRom = 32'hf88080e7;
            10'd38: HREADRom = 32'h10000637;
            10'd39: HREADRom = 32'h00560793;
            10'd40: HREADRom = 32'h00d00593;
            10'd41: HREADRom = 32'h00a00693;
            10'd42: HREADRom = 32'h0007c703;
            10'd43: HREADRom = 32'h00177713;
            10'd44: HREADRom = 32'hfe070ce3;
            10'd45: HREADRom = 32'h00064703;
            10'd46: HREADRom = 32'h0ff77413;
            10'd47: HREADRom = 32'hfeb706e3;
            10'd48: HREADRom = 32'hfed404e3;
            10'd49: HREADRom = 32'h10000737;
            10'd50: HREADRom = 32'h00570713;
            10'd51: HREADRom = 32'h00074783;
            10'd52: HREADRom = 32'h0207f793;
            10'd53: HREADRom = 32'hfe078ce3;
            10'd54: HREADRom = 32'h100007b7;
            10'd55: HREADRom = 32'h00001537;
            10'd56: HREADRom = 32'h00878023;
            10'd57: HREADRom = 32'h15450513;
            10'd58: HREADRom = 32'h00000097;
            10'd59: HREADRom = 32'hf30080e7;
            10'd60: HREADRom = 32'h03f00793;
            10'd61: HREADRom = 32'h00f40c63;
            10'd62: HREADRom = 32'h07600793;
            10'd63: HREADRom = 32'h00f40e63;
            10'd64: HREADRom = 32'h00001537;
            10'd65: HREADRom = 32'h19050513;
            10'd66: HREADRom = 32'hf79ff06f;
            10'd67: HREADRom = 32'h00001537;
            10'd68: HREADRom = 32'h15850513;
            10'd69: HREADRom = 32'hf6dff06f;
            10'd70: HREADRom = 32'h00001537;
            10'd71: HREADRom = 32'h17050513;
            10'd72: HREADRom = 32'hf61ff06f;
            10'd73: HREADRom = 32'h56430a0d;
            10'd74: HREADRom = 32'h6c61572d;
            10'd75: HREADRom = 32'h5220796c;
            10'd76: HREADRom = 32'h45323356;
            10'd77: HREADRom = 32'h7250202e;
            10'd78: HREADRom = 32'h20737365;
            10'd79: HREADRom = 32'h6f66203f;
            10'd80: HREADRom = 32'h65682072;
            10'd81: HREADRom = 32'h0d2e706c;
            10'd82: HREADRom = 32'h0000000a;
            10'd83: HREADRom = 32'h6c6c6177;
            10'd84: HREADRom = 32'h00203e79;
            10'd85: HREADRom = 32'h00000a0d;
            10'd86: HREADRom = 32'h4820203f;
            10'd87: HREADRom = 32'h0d706c65;
            10'd88: HREADRom = 32'h2020760a;
            10'd89: HREADRom = 32'h73726556;
            10'd90: HREADRom = 32'h0d6e6f69;
            10'd91: HREADRom = 32'h0000000a;
            10'd92: HREADRom = 32'h572d5643;
            10'd93: HREADRom = 32'h796c6c61;
            10'd94: HREADRom = 32'h33565220;
            10'd95: HREADRom = 32'h6d204532;
            10'd96: HREADRom = 32'h74696e6f;
            10'd97: HREADRom = 32'h3020726f;
            10'd98: HREADRom = 32'h0a0d312e;
            10'd99: HREADRom = 32'h00000000;
            10'd100: HREADRom = 32'h6e6b6e55;
            10'd101: HREADRom = 32'h206e776f;
            10'd102: HREADRom = 32'h6d6d6f63;
            10'd103: HREADRom = 32'h0d646e61;
            10'd104: HREADRom = 32'h0000000a;
            default: HREADRom = '0;
        endcase
    end
endmodule
