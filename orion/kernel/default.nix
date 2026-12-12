pin: final: _: let
  inherit (pin) version;
  src = (final.fetchzip {inherit (pin) url hash;}).overrideAttrs {outputHashMode = "git";};
  stdenv = final.llvmStdenv;
  # git.kernel.org/pub/scm/devel/pahole/pahole.git/log/?id=72b61b0c, rust modules keep their btf under lto; drop once pahole 1.33 is in nixpkgs
  pahole = final.pahole.overrideAttrs (
    o: {patches = o.patches or [] ++ [../../patches/pahole-lang-exclude-lto.patch];}
  );

  configfile = stdenv.mkDerivation {
    pname = "linux-config";
    inherit version src;
    patches = [../../patches/linux-rust-lto-btf.patch];
    nativeBuildInputs = with final; [
      bison
      flex
      openssl
      pahole
      rustc-unwrapped
      rust-bindgen-unwrapped
    ];
    RUST_LIB_SRC = final.rustPlatform.rustLibSrc;
    hardeningDisable = ["all"];
    dontConfigure = true;
    buildPhase = ''
      patchShebangs scripts
      cp ${./kernel.config} .config
      make LLVM=1 KCONFIG_WARN_UNKNOWN_SYMBOLS=1 KCONFIG_WERROR=1 olddefconfig
      if grep '^CONFIG_' ${./kernel.config} | grep -Fvxf .config; then
        echo "kernel.config: Kconfig dropped the lines above" >&2
        exit 1
      fi
    '';
    installPhase = "cp .config $out";
    dontFixup = true;
  };
in {
  linux-orion = final.linuxManualConfig.override {inherit pahole;} {
    inherit version src stdenv configfile;
    # lore.kernel.org/all/20261105031530.280442-1-tianyaxiong@kylinos.cn, back to is_mapping_symbol for 7.3; drop once a fix is merged
    # lore.kernel.org/all/20261010005227.976-1-linux@alanderk.com; drop once upstream lets rust sit beside lto and btf
    kernelPatches = with final.kernelPatches; [
      bridge_stp_helper
      request_key_helper
      {
        name = "ftrace-module-enable";
        patch = ../../patches/linux-ftrace-module-enable.patch;
      }
      {
        name = "rust-lto-btf";
        patch = ../../patches/linux-rust-lto-btf.patch;
      }
    ];
    config = {
      CONFIG_MODULES = "y";
      CONFIG_FW_LOADER = "y";
      CONFIG_RUST = "y";
    };
  };
}
