pin: final: _: {
  bramble = final.stdenvNoCC.mkDerivation {
    pname = "bramble";
    inherit (pin) version;

    src = final.verify.developerId pin {
      team = "BHGR3PP64J";
      paths = ["Bramble.app"];
    };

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
