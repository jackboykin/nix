pin: final: _: {
  ghostty = final.stdenvNoCC.mkDerivation {
    pname = "ghostty";
    inherit (pin) version;

    src = final.verify.developerId pin {
      team = "24VZTF6M5V";
      paths = ["Ghostty.app"];
    };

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
