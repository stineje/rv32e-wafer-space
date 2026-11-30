"""Render a 4 KiB Wally ROM module from a raw little-endian RV32E image."""
import argparse
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("binary", type=Path)
parser.add_argument("template", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()

image = args.binary.read_bytes()
if not 0 < len(image) <= 4096:
    parser.error("the ROM image must contain 1–4096 bytes")

padded = image + bytes(-len(image) % 4)
words = []
for offset in range(0, len(padded), 4):
    word = int.from_bytes(padded[offset:offset + 4], "little")
    words.append(f"            10'd{offset // 4}: HREADRom = 32'h{word:08x};")

template = args.template.read_text()
if template.count("@ROM_WORDS@") != 1:
    parser.error("expected one @ROM_WORDS@ placeholder in the template")
args.output.write_text(template.replace("@ROM_WORDS@", "\n".join(words)))
