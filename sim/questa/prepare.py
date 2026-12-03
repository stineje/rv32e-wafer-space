"""Generate isolated monitor-specific Wally source overrides."""
import pathlib, re, sys
w = pathlib.Path(sys.argv[1]); out = pathlib.Path('build/monitor'); out.mkdir(parents=True,exist_ok=True)
s = (w/'config/rv32e/config.vh').read_text()
for key,value in {'RESET_VECTOR':"64'h00001000",'UART_SUPPORTED':'1','BOOTROM_SUPPORTED':'1','BOOTROM_PRELOAD':'0','UNCORE_RAM_PRELOAD':'0','UNCORE_RAM_SUPPORTED':'1','UNCORE_RAM_RANGE':"64'h00000FFF"}.items():
    s,n = re.subn(r'(\b'+key+r'\s*=\s*)[^;]+',lambda m:m[1]+value,s)
    if n != 1: raise SystemExit('Unexpected config: '+key)
(out/'config.vh').write_text(s)
s = (w/'src/uncore/uncore.sv').read_text()
s,n = re.subn(r'rom_ahb\s*#\s*\([^;]*?\)\s*bootrom\s*\([^;]*?\);', 'wally_monitor_rom bootrom(.HCLK, .HRESETn, .HSELRom(HSELBootRom), .HADDR(HADDR[11:0]), .HREADY, .HTRANS, .HREADRom(HREADBootRom), .HRESPRom(HRESPBootRom), .HREADYRom(HREADYBootRom));',s)
if n != 1: raise SystemExit('Unexpected uncore ROM instance')
(out/'uncore.sv').write_text(s)
