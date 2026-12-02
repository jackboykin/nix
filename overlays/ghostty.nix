pin: final: _: {
  ghostty = final.stdenvNoCC.mkDerivation {
    pname = "ghostty";
    inherit (pin) version;

    src = final.fetchurl {inherit (pin) url hash;};

    sourceRoot = ".";

    nativeBuildInputs = [final._7zz final.makeBinaryWrapper];

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -R Ghostty.app $out/Applications
      makeWrapper $out/Applications/Ghostty.app/Contents/MacOS/ghostty $out/bin/ghostty
      runHook postInstall
    '';

    meta = {
      mainProgram = "ghostty";
      mainDarwinApp = "Ghostty.app";
    };
  };
}
