# From 245 bytes to GCC. Every step is built by the ones before it, and nothing else.
let
  base = [./cc/base.c ./cc/names.c];
in rec {
  inherit (ours) out run step;

  # the one thing not built. It turns seed.hex into itself, or this fails
  seed = derivation {
    name = "seed";
    system = "x86_64-linux";
    builder = ./seed;
    args = [out ./seed.hex];
    outputHashMode = "recursive";
    outputHash = "sha256-1PX2zklxM62E88si3lGMBf1nOqzLTrUXR/xFOYMacdU=";
  };
  asm = run "asm" seed [./asm.hex];
  mini = run "mini" asm [./mini.asm];
  cc = run "cc" mini (base ++ [./cc/read.c ./cc/type.c ./cc/tree.c ./cc/write.c ./cc/parse.c ./cc/body.c]);
  as = run "as" mini (base ++ [./cc/as.c]);
  ld = run "ld" mini (base ++ [./cc/ld.c]);

  # what comes from our cc
  ours = import ./kit.nix rec {
    inherit as ld;
    compile = name: flags: file: run name cc (flags ++ [file]);
    start = run "start.o" as [./libc/start.s];
    libc = run "libc.o" as [(compile "libc.s" ["-I${./libc/include}"] ./libc/libc.c)];
  };
  gcc4 = import ./gcc4 ours;
}
