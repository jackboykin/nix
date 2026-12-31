#!/usr/bin/env python3
"""x.asm ADDR...: the names just before each address"""
import re, sys
lines = open(sys.argv[1]).read().split("\n")
defs, names, pos = {}, [], 0x400078
def width(t):
    return len(defs[t]) // 2 if t in defs else len(t) // 2
for l in lines:
    m = re.match(r"=(\S+) (\S+)", l)
    if m: defs[m[1]] = m[2]; continue
    for t in re.findall(r'"[^"]*"|#.*|[^\s"]+', l):
        if t[0] == "#": break
        if t[0] == '"': pos += len(t) - 2
        elif t[0] == ":": names.append((pos, t[1:]))
        elif t[0] in "@&": pos += 4
        else: pos += width(t)
for a in sys.argv[2:]:
    a = int(a, 16); n = [x for x in names if x[0] <= a][-1]; print(hex(a), n[1], "+%d" % (a - n[0]))
