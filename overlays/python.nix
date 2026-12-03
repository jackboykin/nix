pin: final: _: let
  hosts = {
    linux = {
      nativeBuildInputs = [final.autoPatchelfHook];
      buildInputs = [final.stdenv.cc.cc.lib];
    };
    darwin.dontFixup = true;
  };
  host = hosts.${final.stdenv.hostPlatform.parsed.kernel.name};
in {
  python-release = final.stdenvNoCC.mkDerivation (host
    // {
      pname = "python";
      inherit (pin) version;

      src = final.verify.attested pin {
        repo = "astral-sh/python-build-standalone";
        identity = "https://github.com/astral-sh/python-build-standalone/.github/workflows/release.yml@refs/heads/main";
      };

      installPhase = ''
        runHook preInstall
        rm -r bin/idle* bin/pip* lib/python3*/site-packages/pip*
        cp -r . $out
        runHook postInstall
      '';

      meta.mainProgram = "python3";
    });
}
