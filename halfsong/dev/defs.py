#!/usr/bin/env python3
"""x.asm: rewrite its '=name bytes' block, one line for every instruction it uses"""
import re, subprocess, sys
f = sys.argv[1]
text = open(f).read()
head, body = text.split("# instructions\n", 1)
body = re.sub(r"\A(=.*\n)*", "", body)
code = re.sub(r'"[^"]*"', " ", "\n".join(re.sub(r"(^|\s)#.*", "", re.sub(r'"[^"]*"', " ", l)) for l in body.split("\n")))
words = sorted({w for w in code.split() if not re.fullmatch(r"([0-9A-F]{2})+", w) and w[0] not in ":@&"})
flat = {"call": "E8", "jmp": "E9"} | {"j" + c: "0F8%X" % n for n, c in enumerate("o no b ae e ne be a s ns p np l ge le g".split())}
def ask(w):
    if w in flat: return flat[w]
    ins = w.replace("_", " ")
    ins = ins.replace("byte [", "byte ptr [").replace("dword [", "dword ptr [").replace("qword [", "qword ptr [")
    drop = 0
    if ins.endswith(","):
        if re.search(r" (al|[a-d]l|r\d+b),$|byte ptr .*,$", ins): ins += "0x11"; drop = 1
        elif re.match(r"mov(abs)? r\w\w?,$", ins): ins = ins.replace("mov ", "movabs ") + "0x1122334455667788"; drop = 8
        else: ins += "0x11223344"; drop = 4
    open("/tmp/d.s", "w").write(".intel_syntax noprefix\n" + ins + "\n")
    r = subprocess.run("as -o /tmp/d.o /tmp/d.s && objcopy -O binary -j .text /tmp/d.o /tmp/d.bin", shell=True, capture_output=True, text=True)
    if r.returncode: sys.exit(f"{w}: {r.stderr}")
    b = open("/tmp/d.bin", "rb").read()
    return b[:len(b) - drop].hex().upper()
names = [w[1:] for w in code.split() if w[0] == ":"] + words
twice = {n for n in names if names.count(n) > 1}
if twice: sys.exit(f"named twice: {twice}")
open(f, "w").write(head + "# instructions\n" + "".join(f"={w} {ask(w)}\n" for w in words) + body)
