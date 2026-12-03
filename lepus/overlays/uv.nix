pin: final: _: {
  uv-release = final.stdenvNoCC.mkDerivation {
    pname = "uv";
    inherit (pin) version;

    src = final.verify.attested pin {
      repo = "astral-sh/uv";
      identity = "https://github.com/astral-sh/uv/.github/workflows/release.yml@refs/heads/main";
    };

    dontFixup = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 uv $out/bin/uv
      runHook postInstall
    '';

    meta.mainProgram = "uv";
  };
}
