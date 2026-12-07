"""Generate isolated monitor-specific Wally source overrides."""
import pathlib, re, sys
w = pathlib.Path(sys.argv[1]); out = pathlib.Path('build/monitor'); out.mkdir(parents=True,exist_ok=True)
external_sram = len(sys.argv) > 2 and sys.argv[2] == '1'
s = (w/'config/rv32e/config.vh').read_text()
for key,value in {'RESET_VECTOR':"64'h00001000",'UART_SUPPORTED':'1','BOOTROM_SUPPORTED':'1','BOOTROM_PRELOAD':'0','UNCORE_RAM_BASE':"64'h80000000",'UNCORE_RAM_PRELOAD':'0','UNCORE_RAM_SUPPORTED':'1','UNCORE_RAM_RANGE':"64'h000000FF",
'EXT_MEM_SUPPORTED': str(int(external_sram)),
'EXT_MEM_BASE': "64'h80008000", 'EXT_MEM_RANGE': "64'h00007FFF"}.items():
    s,n = re.subn(r'(\b'+key+r'\s*=\s*)[^;]+',lambda m:m[1]+value,s)
    if n != 1: raise SystemExit('Unexpected config: '+key)
(out/'config.vh').write_text(s)
s = (w/'src/uncore/uncore.sv').read_text()
s,n = re.subn(r'rom_ahb\s*#\s*\([^;]*?\)\s*bootrom\s*\([^;]*?\);', 'wally_monitor_rom bootrom(.HCLK, .HRESETn, .HSELRom(HSELBootRom), .HADDR(HADDR[11:0]), .HREADY, .HTRANS, .HREADRom(HREADBootRom), .HRESPRom(HRESPBootRom), .HREADYRom(HREADYBootRom));',s)
if n != 1: raise SystemExit('Unexpected uncore ROM instance')
scratchpad = """wally_monitor_scratchpad ram (
      .HCLK, .HRESETn, .HSEL(HSELRam), .HREADY, .HTRANS, .HWRITE,
      .HSIZE, .HADDR(HADDR[7:0]), .HWDATA,
      .HRDATA(HREADRam), .HREADYOUT(HREADYRam), .HRESP(HRESPRam));"""
s, n = re.subn(r'ram_ahb\s*#\s*\([^;]*?\)\s*ram\s*\([^;]*?\);', scratchpad, s)
if n != 1: raise SystemExit('Unexpected uncore RAM instance')
(out/'uncore.sv').write_text(s)
