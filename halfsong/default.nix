# From 245 bytes to GCC. Every step is built by the ones before it, and nothing else.
let
  base = [./cc/base.c ./cc/names.c];
in rec {
  inherit (ours) out run step;

  # the one thing not built: 245 bytes, or F5, and that is its name. It turns f5.hex into itself, or this fails
  f5 = derivation {
    name = "f5";
    system = "x86_64-linux";
    builder = ./f5;
    args = [out ./f5.hex];
    outputHashMode = "recursive";
    outputHash = "sha256-1PX2zklxM62E88si3lGMBf1nOqzLTrUXR/xFOYMacdU=";
  };
  asm = run "asm" f5 [./asm.hex];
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

  # and from the first GCC
  by4 = import ./kit.nix rec {
    inherit as ld;
    inherit (ours) runner awk;
    compile = byGcc gcc4.cc1;
    start = run "start.o" as [./libc/start-gcc.s];
    libc = libcBy compile;
  };
  libcBy = compile: run "libc.o" as [(compile "libc.s" ["-fno-builtin" "-I${./libc/include}"] ./libc/libc.c)];
  byGcc = cc1: name: flags: file:
    step name cc1 (["-quiet" "-w" "-O2" "-fno-strict-aliasing" "-fno-asynchronous-unwind-tables"] ++ flags ++ [file "-o" out]);
  gcc5 = import ./gcc5 {
    kit = by4;
    cxx = name: flags: byGcc gcc4.cc1plus name (["-frandom-seed=${name}"] ++ flags); # or it makes names up
  };

  # and from GCC 5, with its own C++ library
  by5 = import ./kit.nix rec {
    inherit as ld;
    inherit (ours) runner awk;
    compile = byGcc gcc5.cc1;
    inherit (by4) start;
    libc = libcBy compile;
  };
  math = import ./math by5;
  stdcxx = {
    inherit (gcc5) source;
    headers = import ./stdcxx {
      kit = ours;
      inherit (gcc5) source;
    };
  };
  gcc16 = import ./gcc16 {
    kit = by5;
    cxx = byGcc gcc5.cc1plus;
    inherit stdcxx math;
  };

  # from GCC 16 on, with an assembler and a linker that know all that it does
  grown = tool: grownWith tool [] [];
  grownWith = tool: flags: objects: let
    view = ["mount.h" "view.h"];
    parts = {
      room = ["mount.h"];
      enter = view;
      names = ["tree.h"];
      pack = ["tree.h"];
      lay = view;
      into = view;
      switch = view;
    };
    compile = byGcc gcc16.cc1plus;
    source = builtins.path {
      name = "${tool}-source";
      path = ./grown;
      filter = file: _: builtins.elem (baseNameOf file) (["${tool}.cc" "base.h" "x86.h"] ++ (parts.${tool} or [])); # a change to one is none to the others
    };
  in
    run tool ld ([by5.start (run "${tool}.o" as [(compile "${tool}.s" (["-std=gnu++23" "-fno-exceptions" "-fno-rtti" "-nostdinc" "-I${./libc/include}"] ++ flags) "${source}/${tool}.cc")])] ++ objects ++ [by5.libc]);
  by16 = import ./kit.nix {
    inherit (ours) runner awk;
    inherit (by5) start libc;
    as = grown "as";
    ld = grown "ld";
    compile = name: flags: file: step name gcc16.cc1 (["-quiet" "-w"] ++ flags ++ [file "-o" out]);
  } // {
    ar = grown "ar";
    room = grown "room";
    names = grown "names";
    pack = grown "pack";
    enter = grown "enter";
    switch = grown "switch";
    lay = grown "lay";
    into = grown "into";
  };
  include = import ./gcc16/include.nix {
    kit = by16;
    inherit (gcc16) source;
  };
  linux = import ./linux {kit = by16;};
  # two of its objects are compiled from a copy of the whole directory, so to change a word in there is to build
  # everything again. That it asks the store first is said here instead, until then
  glibc = scopedImport {fetchTree = t: fetchTarball {inherit (t) url; sha256 = t.narHash;};} ./glibc {
    kit = by16;
    inherit include;
    kernel = linux.headers;
    builtins' = libgcc.objects;
  };
  libgcc = import ./libgcc {
    kit = by16;
    inherit gcc16 include;
    libc = [glibc.headers linux.headers];
    libraries = [glibc.libc glibc.loader];
  };
  cplusplus = import ./cplusplus {
    kit = by16;
    cxx = name: flags: file: step name gcc16.cc1plus (["-quiet" "-w"] ++ flags ++ [file "-o" out]);
    inherit gcc16 include;
    libc = [glibc.headers linux.headers];
    libraries = [glibc.libm glibc.libc glibc.loader libgcc.libgcc_s "-if-needed"] ++ glibc.nonshared ++ libgcc.objects;
    crt = {
      begin = libgcc.crtbegin;
      end = libgcc.crtend;
    };
  };
  zlib = zlibOf "${gcc16.source}/zlib";
  zlibOf = source: import ./zlib {
    kit = by16;
    inherit source;
    headers = [include glibc.headers linux.headers];
    libraries = [glibc.libc glibc.loader];
  };
  usr = usrWith zlib;
  usrWith = zlib: import ./usr.nix {
    kit = by16;
    inherit glibc libgcc cplusplus zlib linux include;
  };
}
