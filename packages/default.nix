# What it takes to build what others wrote the way they build it
{
  halfsong,
  cpu, # of whom this is for. Only `tuned` packages ask
}: let
  inherit (halfsong) usr grownWith;
  kit = halfsong.by16;
  inherit (kit) run step;
  inherit (builtins) concatMap;
  tarball = url: sha256: fetchTarball {inherit url sha256;};
  file = url: hash:
    derivation {
      name = baseNameOf url;
      system = "builtin";
      builder = "builtin:fetchurl";
      inherit url;
      urls = [url];
      outputHashMode = "flat";
      outputHash = hash;
      preferLocalBuild = true;
      unpack = false;
      executable = false;
    };
  # where each package comes from: every group of recipes/ has its own
  sources = builtins.foldl' (all: f: all // builtins.fromJSON (builtins.readFile (./sources + "/${f}"))) {} (builtins.attrNames (builtins.readDir ./sources));
  major = builtins.head (builtins.splitVersion sources.llvm.version);
  vendored = import ./cargo.nix {inherit kit file;};

  # ---- LLVM, as its makers ship it. It comes as .zst, and this much of zstd reads that

  zstd = "${tarball "https://github.com/facebook/zstd/releases/download/v1.5.7/zstd-1.5.7.tar.gz" "sha256-tNFWIT9ydfozB8dWcmTMuZLCQmQudTFJIkSr0aG7S44="}/lib";
  unpack = grownWith "unpack" ["-I${zstd}"] (map (f:
      kit.object ["-O2" "-DZSTD_DISABLE_ASM" "-DZSTD_LEGACY_SUPPORT=0" "-DZSTD_MULTITHREAD=0" "-DZSTD_TRACE=0" "-DZSTD_NO_INTRINSICS" "-I${zstd}" "-I${zstd}/common"] "${zstd}/${f}.c") [
      "common/debug" "common/entropy_common" "common/error_private" "common/fse_decompress" "common/xxhash" "common/zstd_common"
      "decompress/huf_decompress" "decompress/zstd_ddict" "decompress/zstd_decompress_block" "decompress/zstd_decompress"
    ]);
in rec {
  inherit kit unpack sources;
  llvm-shipped = file sources.llvm.url sources.llvm.hash;
  libclang = run "libclang" unpack [llvm-shipped "lib/libclang.so" "lib/libclang.so.${major}.1" "lib/libclang.so.${sources.llvm.version}"];
  # what a person wants of it, and a build does not
  llvm-tools = run "llvm-tools" unpack ([llvm-shipped] ++ map (b: "bin/${b}") ["clangd" "clang-format" "clang-tidy" "llvm-addr2line" "llvm-dwp" "llvm-profdata" "llvm-symbolizer"]);
  llvm = run "llvm" unpack ([llvm-shipped]
    ++ map (b: "bin/${b}") ["clang" "clang++" "clang-${major}" "clang-cpp" "lld" "llvm-ar" "llvm-ranlib" "llvm-nm" "llvm-objcopy" "llvm-objdump" "llvm-readelf" "llvm-readobj" "llvm-size" "llvm-strings" "llvm-strip" "llvm-cxxfilt"]
    ++ ["lib/clang"]);

  # runs a command where /usr is only what is said
  roomWith = things: name: command: step name kit.room (concatMap (t: ["-usr" t]) things ++ command);
  busybox = busyboxFor null;
  busyboxFor = import ./busybox {
    inherit kit;
    room = roomWith ([usr] ++ compilers);
    source = tarball "https://busybox.net/downloads/busybox-1.37.0.tar.bz2" "sha256-tDFhcU0GUX3/ct2Hw+Ad8iNyMl0GWovhQynLgooh+qU=";
  };
  # What holds for all that is compiled, also by who takes no CFLAGS: a write past the end of something, or past the stack,
  # ends the program; what it calls is found before it starts, and read-only from then on. Many list more names than they have
  always = ["-fuse-ld=lld" "-fstack-protector-strong" "-fstack-clash-protection" "$-Wl,-z,now" "$-Wl,--undefined-version"];
  # the names that build scripts ask for. They lead to what is beside them, for clang reads its .cfg where it is itself
  names = kit.tree "compiler-names" (
    map (n: kit.named "bin/${n.name}" n.value) (builtins.attrValues (builtins.mapAttrs (name: value: {inherit name value;}) {
      "ld.lld" = "lld";
      ld = "lld";
      cc = "clang";
      gcc = "clang";
      "c++" = "clang++";
      "g++" = "clang++";
      cpp = "clang-cpp";
      ar = "llvm-ar";
      nm = "llvm-nm";
      objcopy = "llvm-objcopy";
      objdump = "llvm-objdump";
      ranlib = "llvm-ranlib";
      readelf = "llvm-readelf";
      size = "llvm-size";
      strings = "llvm-strings";
      strip = "llvm-strip";
      "c++filt" = "llvm-cxxfilt";
    }))
    # clang hands what it does not know, Ada and Fortran, to gcc. That is clang here, and so on without end: so it is told of none
    ++ map (n: kit.text "bin/${n}.cfg" (builtins.concatStringsSep "\n" (always ++ ["-ccc-gcc-name none" ""]))) ["clang" "clang++"]
  );
  compilers = [llvm names];
  # views merge directories, and a link to one is not one: a package is made of files
  solid = name: thing: roomWith [busybox usr] name ["/usr/bin/busybox" "cp" "-rL" thing kit.out];
  # what its makers ship is only put in place: TO=FROM, a directory each
  shipped = name: parts: roomWith [busybox usr] name (["/usr/bin/sh" "-euc" "export PATH=/usr/bin; for p in \"$@\"; do mkdir -p $0/\${p%%=*}; cp -r \${p#*=}/. $0/\${p%%=*}; chmod -R u+w $0; done" kit.out] ++ parts);
  ground = solid "ground" usr;
  # build scripts like to write down when they ran. Here that is always the same day, the one compilers are told
  date = roomWith [busybox usr] "date" ["/usr/bin/sh" "-euc" "export PATH=/usr/bin; mkdir -p $0/bin; printf '#!/usr/bin/sh\nexec /usr/bin/busybox date -d @$SOURCE_DATE_EPOCH \"$@\"\n' >$0/bin/date; chmod +x $0/bin/date" kit.out];
  base = [ground date] ++ compilers ++ [busybox];
  # packages, and all that they use
  whole = list:
    map (p: p.package) (builtins.genericClosure {
      startSet = map (p: {key = p.drvPath; package = p;}) list;
      operator = p: map (u: {key = u.drvPath; package = u;}) (p.package.uses or []);
    });
  package = import ./package.nix {inherit kit cpu base whole vendored;};
  packages = import ./recipes.nix {inherit file vendored sources libclang llvm-tools compilers package shipped;};
  initrd = import ./initrd.nix {inherit kit package packages whole roomWith base ground;};
  boot = import ./boot.nix {inherit package packages;};
  kernel = import ./kernel.nix {
    inherit package packages libclang;
    pin = sources.linux;
  };
}
