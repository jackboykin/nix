pin: final: _: {
  python-release = final.stdenvNoCC.mkDerivation {
    pname = "python";
    inherit (pin) version;

    src = final.fetchurl {inherit (pin) url hash;};

    dontFixup = true;

    installPhase = ''
      runHook preInstall
      rm -r bin/idle* bin/pip* lib/python3*/site-packages/pip*
      cp -r . $out
      runHook postInstall
    '';

    meta.mainProgram = "python3";
  };
}
