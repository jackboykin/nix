"""A system in a virtual machine, and terminals to talk to it. The store is the one of this machine, and the root is in
memory, so one is there in seconds and nothing is left of it. qemu is that of the nixpkgs orion knows"""
import atexit, fcntl, os, re, shutil, socket, subprocess, sys, tempfile, threading, time
sys.stdout.reconfigure(line_buffering=True)
HERE = os.path.dirname(os.path.realpath(__file__))
run = lambda *a, **k: subprocess.run(a, check=True, stdout=subprocess.PIPE, text=True, **k).stdout.strip()

def built(**parts):
    """each of them, in Nix: where it is, built in our turn. c is all there is here, p all there is in nixpkgs"""
    all = 'let p = import <nixpkgs> {}; in p.linkFarm "parts" { ' + " ".join(f"{n} = {e};" for n, e in parts.items()) + " }"
    # what is there already needs no turn
    r = subprocess.run(["nix", "build", "--offline", "-j0", "--no-link", "--print-out-paths", "--impure", "--expr", f"let c = import ./.; in {all}"], cwd=f"{HERE}/..", stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    if r.returncode: r = subprocess.run([f"{HERE}/../dev/try", f"={all}"], stdout=subprocess.PIPE, text=True)
    if r.returncode: sys.exit(r.stdout)
    at = r.stdout.split()[-1]
    return {n: os.path.realpath(f"{at}/{n}") for n in parts}

wrong = []
def check(what, got, want):
    """want is the same, or a pattern for it"""
    ok = bool(want.search(got)) if isinstance(want, re.Pattern) else got == want
    print(f"{'  ' if ok else 'NO'} {what}: {got if ok else f'{got!r}, not {want!r}'}", flush=True)
    if not ok: wrong.append(what)
def verdict(): sys.exit(f"{len(wrong)} are wrong: {wrong}" if wrong else print("all as it should be"))

def archive(files):
    """an initrd: a name, and what is in it; None is a directory"""
    out = b""
    for i, (name, data) in enumerate([*files.items(), ("TRAILER!!!", "")]):
        n, mode, data = name.encode() + b"\0", 0o40755 if data is None else 0o100644, (data or "").encode()
        h = b"070701" + b"".join(b"%08X" % v for v in (i + 1, mode, 0, 0, 1, 0, len(data), 0, 0, 0, 0, len(n), 0)) + n
        out += h + b"\0" * (-len(h) % 4) + data + b"\0" * (-len(data) % 4)
    return out

def clean(raw): return re.sub(r"\x1b[\[\]()P][0-9;?=:/a-zA-Z-]*[a-zA-Z\\\x07]?|\r", "", raw.decode(errors="replace"))

class Terminal:
    """what is said on one of its lines, and by us"""
    def __init__(t, vm, get, put):
        t.vm, t.put, t.raw, t.seen = vm, put, b"", 0
        threading.Thread(target=t.listen, args=(get,), daemon=True).start()
    def listen(t, get):
        while d := os.read(get, 65536): t.raw += d
    def until(t, what, limit=60):
        end = time.time() + limit
        while time.time() < end and t.vm.poll() is None:
            upto = len(t.raw)
            if re.search(what, text := clean(t.raw[t.seen:upto])): t.seen = upto; return text
            time.sleep(0.02)
        sys.exit(f"{clean(t.raw)[-5000:]}\nit never said {what!r}")
    def all(t): return clean(t.raw)
    def say(t, line, end="\n"): os.write(t.put, (line + end).encode())
    def plain(t):                               # bash, and nothing but what was asked for
        t.say("PS1=; export SYSTEMD_PAGER=cat PAGER=cat SYSTEMD_COLORS=0 COLUMNS=200; stty -echo -onlcr; bind 'set enable-bracketed-paste off'")
        t("")
        return t
    def __call__(t, line, limit=120):
        t.say(f"{line}\necho =do''ne=")
        return t.until("=done=", limit).split("=done=")[0].strip()
    def must(t, line, limit=900):
        said = t(f"{{ {line}\n}} && echo fine || echo WRONG", limit)
        if not said.endswith("fine"): sys.exit(f"{line}\n{said}")
        return said[:-4].strip()

class Machine:
    """one that runs, until it is let go of. root is a shell, where the kernel's command line has systemd.debug_shell=ttyS1"""
    def __init__(m, qemu, *given, memory=4):
        m.turn = open("/tmp/chain-vm.lock", "w"); fcntl.flock(m.turn, fcntl.LOCK_EX)    # one at a time for all checkouts
        m.at, m.began = tempfile.mkdtemp(prefix="chain-vm."), time.time()
        line = f"{m.at}/root"
        m.vm = subprocess.Popen([f"{qemu}/bin/qemu-system-x86_64", "-enable-kvm", "-cpu", "host", "-smp", "6", "-m", f"{memory}G", "-nographic", "-no-reboot", "-nic", "user,model=virtio-net-pci",
            "-device", "virtio-rng-pci", *given, "-serial", "mon:stdio", "-serial", f"unix:{line},server=on,wait=off"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        atexit.register(m.off)
        m.console = Terminal(m.vm, m.vm.stdout.fileno(), m.vm.stdin.fileno())
        while not os.path.exists(line) and m.vm.poll() is None: time.sleep(0.05)
        m.line = socket.socket(socket.AF_UNIX); m.line.connect(line)
        m.root = Terminal(m.vm, m.line.fileno(), m.line.fileno())
    def __enter__(m): return m
    def __exit__(m, *_): m.off()
    def off(m): m.vm.kill(); m.vm.wait(); shutil.rmtree(m.at, ignore_errors=True); m.turn.close()
    def shell(m):                               # root's, once there is one
        while m.vm.poll() is None and not clean(m.root.raw).endswith("# "): m.root.say(""); time.sleep(0.5)
        return m.root.plain()
    def login(m):
        m.console.until("login: ", 240); m.took = time.time() - m.began
        m.console.say("jack"); m.console.until("Password: "); m.console.say("right"); m.console.until("[$❯] ")
        return m.console
    def end(m, how="poweroff"): m.root.say(f"systemctl {how}"); m.vm.wait(150)

# the store comes from outside, no disk of a fstab is there, and where a view has no /etc the root gets one of its own
WITHIN = archive({
    "etc/systemd/system/sysroot-nix-store.mount": "[Unit]\nDefaultDependencies=no\n[Mount]\nWhat=store\nWhere=/sysroot/nix/store\nType=9p\nOptions=trans=virtio,version=9p2000.L,msize=1048576,cache=loose,ro\n",
    "etc/systemd/system/view.service.d": None,
    "etc/systemd/system/view.service.d/store.conf": "[Unit]\nRequiresMountsFor=/sysroot/nix/store\nWants=factory.service\n",
    "etc/systemd/system/factory.service": "[Unit]\nDefaultDependencies=no\nAfter=view.service\nBefore=initrd-fs.target\nConditionPathExists=!/sysroot/usr/etc\n"
        "[Service]\nType=oneshot\nRootDirectory=/sysroot\nExecStart=/usr/bin/cp -r /usr/share/factory/etc/. /etc\n",
})
# orion, in Nix, with more modules: for one of two that differ, and for one without its desktop
def orion(*modules): return f'(c.tested [ {" ".join(modules)} ]).config.system.build.toplevel'
def light(which): return orion("{ disabledModules = [./orion/plasma.nix ./orion/kwi.nix]; }", f'(import ./test/which.nix "{which}")')
def before(e):
    """the same of this repository as it was, if WAS says where that is: an update goes from there to here"""
    was = os.environ.get("WAS")
    return f"(let c = import {was}; in {e.replace('./', was + '/')})" if was else e
KERNEL = "c.orion.config.system.build.kernel"

class Booted(Machine):
    """started in a view by our kernel and initrd. parts has both, and qemu; line is what else the kernel is told"""
    parts = {"qemu": "p.qemu_kvm", "kernel": KERNEL, "image": f"{KERNEL}.kernel", "initrd": f'(c.workshop.initrd {{ kernel = {KERNEL}; modules = ["9p" "9pnet_virtio" "virtio_net" "virtio_pci" "virtio_rng"]; }})'}
    def __init__(m, parts, view, *given, line="", **more):
        with tempfile.NamedTemporaryFile(prefix="chain-initrd.") as f:
            whole = open(parts["initrd"], "rb").read(); f.write(whole + bytes(-len(whole) % 4) + WITHIN); f.flush()
            modules = f"{parts['image']}/lib/modules"
            super().__init__(parts["qemu"], *given, "-kernel", f"{modules}/{os.listdir(modules)[0]}/vmlinuz", "-initrd", f.name, "-virtfs", "local,path=/nix/store,security_model=none,mount_tag=store,readonly=on",
                "-append", f"{line} rw root=tmpfs fstab=0 view={os.path.basename(os.path.realpath(view))} console=ttyS0 loglevel=4 quiet systemd.show_status=false panic=-1 systemd.debug_shell=ttyS1", **more)
            m.console.until(".")                # by now it has read what it is given
