pin: final: _: {
  rocm = final.stdenv.mkDerivation {
    pname = "rocm";
    inherit (pin) version;

    src = final.fetchurl {inherit (pin) url hash;};
    sourceRoot = ".";

    nativeBuildInputs = [final.autoPatchelfHook];
    buildInputs = [final.stdenv.cc.cc.lib];
    autoPatchelfIgnoreMissingDeps = ["libpython*" "libtinfo*"];

    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/bin $out/lib $out/share
      cp -a .info .kpack amdgcn llvm include $out/
      cp -a bin/{hipcc,hipconfig,rocminfo,rocm_agent_enumerator,offload-arch} $out/bin/
      cp -a lib/llvm lib/rocm_sysdeps lib/cmake $out/lib/
      cp -a lib/lib{amdhip64,hiprtc,hiprtc-builtins,hsa-runtime64,amd_comgr,rocprofiler-register,rocm_kpack}.so* $out/lib/
      cp -a share/hip $out/share/
      runHook postInstall
    '';
  };
}
