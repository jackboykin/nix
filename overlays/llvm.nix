pin: final: prev: let
  inherit (prev) lib;
  inherit (pin) version;

  root = "LLVM-${version}-Linux-X64";
  shipped = [
    "bin/clang"
    "bin/clang++"
    "bin/clang-cpp"
    "bin/clang-${lib.versions.major version}"
    "bin/clangd"
    "bin/clang-format"
    "bin/clang-tidy"
    "bin/lld"
    "bin/llvm-addr2line"
    "bin/llvm-ar"
    "bin/llvm-cxxfilt"
    "bin/llvm-dwp"
    "bin/llvm-nm"
    "bin/llvm-objcopy"
    "bin/llvm-objdump"
    "bin/llvm-profdata"
    "bin/llvm-ranlib"
    "bin/llvm-readelf"
    "bin/llvm-readobj"
    "bin/llvm-size"
    "bin/llvm-strings"
    "bin/llvm-strip"
    "bin/llvm-symbolizer"
    "lib/clang"
    "lib/libclang.so"
    "lib/libclang.so.${lib.versions.majorMinor version}"
    "lib/libclang.so.${version}"
  ];
  inherit (final.stdenv.cc) libc;
  gcc = final.stdenv.cc.cc;
  triple = final.stdenv.hostPlatform.config;
  cxx = "${gcc}/include/c++/${gcc.version}";

  config = final.writeText "clang.cfg" ''
    --gcc-install-dir=${gcc}/lib/gcc/${triple}/${gcc.version}
    --ld-path=<CFGDIR>/../libexec/ld.lld
    -fuse-ld=lld
    -B${libc}/lib
    -idirafter ${libc.dev}/include
    $-Wl,-L${libc}/lib
    $-Wl,-L${gcc.lib}/lib
    $-Wl,-rpath,${gcc.lib}/lib
    $-Wl,--dynamic-linker=${libc}/lib/ld-linux-x86-64.so.2
    $-Wl,-z,now
  '';

  linker = final.writeScript "ld.lld" ''
    #!${final.runtimeShell}
    exec "''${0%/*}/../bin/ld.lld" "$@" ''${LD_RUN_PATH:+-rpath "$LD_RUN_PATH"}
  '';

  hook = final.writeText "llvm.sh" ''
    export CC=clang CXX=clang++
    for tool in ar ld nm objcopy objdump ranlib readelf size strings strip; do
      export "''${tool^^}=$tool"
    done
    for output in $(getAllOutputNames); do
      export LD_RUN_PATH=''${LD_RUN_PATH:+$LD_RUN_PATH:}''${!output}/lib
    done

    findLibraries() {
      addToSearchPath CPATH "$1/include"
      addToSearchPath LIBRARY_PATH "$1/lib"
      addToSearchPath LD_RUN_PATH "$1/lib"
    }
    addEnvHooks "$targetOffset" findLibraries
  '';
in {
  clang-release = final.stdenvNoCC.mkDerivation (self: {
    pname = "llvm";
    inherit version;
    src = final.fetchurl {inherit (pin) url hash;};

    nativeBuildInputs = [final.autoPatchelfHook final.makeBinaryWrapper final.zstd];
    buildInputs = [gcc.lib final.zlib];

    unpackPhase = ''
      zstd -dc --long=31 $src | tar x ${lib.escapeShellArgs (map (p: "${root}/${p}") shipped)}
    '';

    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      mkdir $out
      cp -a ${root}/bin ${root}/lib $out
      install -D ${linker} $out/libexec/ld.lld
      install -Dm644 ${hook} $out/nix-support/setup-hook

      cd $out/bin
      cp ${config} ${triple}.cfg
      ln -s clang cc
      ln -s clang++ c++
      ln -s clang-cpp cpp
      ln -s lld ld
      ln -s lld ld.lld
      ln -s llvm-cxxfilt c++filt
      for tool in addr2line ar dwp nm objcopy objdump ranlib readelf size strings strip; do
        ln -s llvm-$tool $tool
      done
      for tool in clangd clang-tidy; do
        wrapProgram $out/bin/$tool \
          --suffix C_INCLUDE_PATH : ${libc.dev}/include \
          --suffix CPLUS_INCLUDE_PATH : ${cxx}:${cxx}/${triple}:${libc.dev}/include
      done
      runHook postInstall
    '';

    passthru = {
      cc = self.finalPackage;
      bintools = self.finalPackage;
      inherit libc;
      isClang = true;
      isLLVM = true;
      targetPrefix = "";
      defaultHardeningFlags = [];
    };

    meta.mainProgram = "clang";
  });

  llvmStdenv = final.overrideCC final.stdenv final.clang-release;
  tune = lib.genAttrs ["CFLAGS" "CXXFLAGS"] (
    _: "-march=znver4 -fstack-protector-strong -D_FORTIFY_SOURCE=3"
  );
}
