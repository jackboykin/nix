pin: final: _: {
  rustnet = final.stdenvNoCC.mkDerivation {
    pname = "rustnet";
    inherit (pin) version;

    src = final.fetchurl {inherit (pin) url hash;};

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 rustnet $out/bin/rustnet
      runHook postInstall
    '';

    meta.mainProgram = "rustnet";
  };
}
