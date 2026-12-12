src: final: _: let
  inherit (final) rocm;
  cc = final.stdenv.cc.cc;
  libs = "${cc.lib}/lib:${cc.libgcc}/lib";
in {
  radiance = final.stdenv.mkDerivation {
    pname = "radiance";
    version = src.shortRev;
    inherit src;

    nativeBuildInputs = [final.cmake final.ninja];
    hardeningDisable = ["format"];

    env = {
      ROCM_PATH = rocm;
      HIPFLAGS = toString [
        "--gcc-toolchain=${cc}"
        "-idirafter ${final.glibc.dev}/include"
        "-B${final.glibc}/lib"
        "-L${final.glibc}/lib"
        "-L${cc.lib}/lib"
        "-L${cc.libgcc}/lib"
        "-Wl,-rpath,${libs}"
        "-Wl,--dynamic-linker=${final.stdenv.cc.bintools.dynamicLinker}"
      ];
    };

    cmakeFlags = [
      "-DRAD_WITH_HIP=ON"
      "-DRAD_GPU_TARGETS=gfx1201"
      "-DRAD_BUILD_TESTS=OFF"
      "-DRAD_WITH_FFMPEG=OFF"
      "-DCMAKE_HIP_COMPILER=${rocm}/lib/llvm/bin/clang++"
      "-DCMAKE_HIP_COMPILER_ROCM_ROOT=${rocm}"
      "-DCMAKE_PREFIX_PATH=${rocm}"
    ];

    meta.mainProgram = "radiance";
  };
}
