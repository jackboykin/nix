#!/usr/bin/env python3
"""x.s MEMSZ TITLE...: the hex the seed reads, each line beside the instruction it is"""
import re, subprocess, sys
src, mem, title = sys.argv[1], int(sys.argv[2], 0), sys.argv[3:]
lst = subprocess.run(["as", "-al", "--listing-lhs-width=4", "-o", "/tmp/x.o", src], capture_output=True, text=True, check=True).stdout
subprocess.run(["objcopy", "-O", "binary", "-j", ".text", "/tmp/x.o", "/tmp/x.bin"], check=True)
code = open("/tmp/x.bin", "rb").read()
size = 0x78 + len(code)
le = lambda v, n: v.to_bytes(n, "little").hex().upper()
out = ["# " + t for t in title] + [""]
def row(h, c): out.append(f"{' '.join(h[i:i+2] for i in range(0, len(h), 2)):<30} # {c}")
row("7F454C46", "an ELF file"); row("02010100", "64-bit, little endian"); row("00" * 8, "")
row(le(2, 2) + le(62, 2), "a program, for x86-64"); row(le(1, 4), "")
row(le(0x400078, 8), "starts at start"); row(le(64, 8), "one segment, described at 40"); row("00" * 8, "")
row("00" * 4, ""); row(le(64, 2) + le(56, 2) + le(1, 2), ""); row("00" * 6, "")
row(le(1, 4), "load"); row(le(7, 4), "read, write and run"); row(le(0, 8), "the whole file"); row(le(0x400000, 8), "at 400000"); row(le(0x400000, 8), "")
row(le(size, 8), "size in the file"); row(le(mem, 8), "size in memory"); row(le(0x1000, 8), "")
out.append("")
pos = 0
for n, line in enumerate(open(src), 1):
    line = line.rstrip()
    if line.startswith(".intel") : continue
    m = re.findall(rf"^[ \t]*{n}[ \t]+([0-9a-f]{{4}})?[ \t]*((?:[0-9A-F]{{2,8}} ?)+)", lst, re.M)
    h = "".join(x[1].replace(" ", "") for x in m)
    if not h: out.append(("# " + line) if line else ""); continue
    k = len(h) // 2
    h = code[pos:pos + k].hex().upper(); pos += k
    ins, _, rem = line.strip().partition("#")
    row(h, f"{ins.strip():<26}{rem.strip()}".rstrip())
assert pos == len(code), (pos, len(code))
print("\n".join(re.sub(r" +#? *$", "", l) if l.endswith("# ") else l for l in out))
