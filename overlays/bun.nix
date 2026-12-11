pin: final: _: let
  hosts = {
    linux.nativeBuildInputs = [final.autoPatchelfHook];
    darwin.dontFixup = true;
  };
in {
  bun = final.stdenvNoCC.mkDerivation (hosts.${final.stdenv.hostPlatform.parsed.kernel.name}
    // {
      pname = "bun";
      inherit (pin) version;
      src = final.verify.npmSignature pin ../keys/npm-registry.pem;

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
