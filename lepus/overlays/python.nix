pin: final: _: {
  python-release = final.stdenvNoCC.mkDerivation {
    pname = "python";
    inherit (pin) version;

    src = final.verify.attested pin {
      repo = "astral-sh/python-build-standalone";
      identity = "https://github.com/astral-sh/python-build-standalone/.github/workflows/release.yml@refs/heads/main";
    };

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
