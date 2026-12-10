pin: final: _: let
  hosts = {
    linux = {
      src = final.verify.npmSignature pin ../keys/npm-registry.pem;
      nativeBuildInputs = [final.autoPatchelfHook];
    };
    darwin = {
      src = final.verify.developerId pin {
        team = "7FRXF46ZSN";
        paths = ["package/bin/bun"];
      };
      dontFixup = true;
    };
  };
  host = hosts.${final.stdenv.hostPlatform.parsed.kernel.name};
in {
  bun = final.stdenvNoCC.mkDerivation (host
    // {
      pname = "bun";
      inherit (pin) version;

      dontConfigure = true;
      dontBuild = true;

      installPhase = ''
        runHook preInstall
        install -Dm755 bin/bun $out/bin/bun
        ln -s bun $out/bin/bunx
        runHook postInstall
      '';
    });
}
