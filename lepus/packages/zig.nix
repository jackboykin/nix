pins: final: _: let
  zig = pname: let
    pin = pins.${pname};
  in
    final.stdenvNoCC.mkDerivation {
      inherit pname;
      inherit (pin) version;
      src = final.verify.minisign pin ../../keys/zig.pub;
      dontConfigure = true;
      dontBuild = true;
      dontFixup = true;
      installPhase = ''
        runHook preInstall
        mkdir -p $out/bin $out/libexec/${pname}
        cp -r lib zig $out/libexec/${pname}
        ln -s ../libexec/${pname}/zig $out/bin/${pname}
        runHook postInstall
      '';
    };
in {
  zigpkgs = {
    stable = zig "zig";
    nightly = zig "zig-nightly";

    zls = final.stdenvNoCC.mkDerivation {
      pname = "zls";
      inherit (pins.zls) version;
      src = final.verify.minisign pins.zls ../../keys/zls.pub;
      sourceRoot = ".";
      dontConfigure = true;
      dontBuild = true;
      dontFixup = true;
      installPhase = ''
        runHook preInstall
        install -Dm755 zls $out/bin/zls
        runHook postInstall
      '';
    };
  };
}
