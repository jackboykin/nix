#!/usr/bin/env python3
"""ATTR ADDR...: which function of a linked program each address is in"""
import json, subprocess, struct, sys
attr, addrs = sys.argv[1], [int(a, 16) for a in sys.argv[2:]]
run = lambda *a: subprocess.run(a, capture_output=True, text=True).stdout
d = json.loads(run("nix", "derivation", "show", "-f", ".", attr)); d = d.get("derivations", d); d = list(d.values())[0]
at, found = 0x400078, []
def sections(f):
    b = open(f, "rb").read(); off, = struct.unpack_from("<Q", b, 40); n, = struct.unpack_from("<H", b, 60)
    return b, [struct.unpack_from("<IIQQQQIIQQ", b, off + 64 * i) for i in range(n)]
for f in d["args"][1:]:
    b, s = sections(f)
    for i, h in enumerate(s):
        if h[2] & 2 and h[2] & 4 and h[1] != 8:
            if h[8] > 1: at = at + h[8] - 1 & -h[8]
            for a in addrs:
                if at <= a < at + h[5]:
                    y = next(x for x in s if x[1] == 2); names = s[y[6]]; best = None
                    for k in range(y[4], y[4] + y[5], 24):
                        nm, info, _, shndx, v, _ = struct.unpack_from("<IBBHQQ", b, k)
                        if shndx == i and nm and v <= a - at and (not best or v >= best[0]): best = (v, b[names[4] + nm:b.index(b"\0", names[4] + nm)].decode())
                    print(hex(a), f[44:], best and best[1], "+%d" % (a - at - best[0]) if best else "")
            at += h[5]
