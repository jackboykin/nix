pin: final: _: {
  bramble = final.stdenvNoCC.mkDerivation {
    pname = "bramble";
    inherit (pin) version;

    src = final.fetchurl {inherit (pin) url hash;};

    sourceRoot = ".";

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -R Bramble.app $out/Applications
      runHook postInstall
    '';

    meta.mainDarwinApp = "Bramble.app";
  };
}
