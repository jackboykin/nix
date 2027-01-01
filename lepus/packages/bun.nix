pin: final: _: {
  bun = final.stdenvNoCC.mkDerivation {
    pname = "bun";
    inherit (pin) version;
    src = final.verify.npmSignature pin ../../keys/npm-registry.pem;

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 bin/bun $out/bin/bun
      ln -s bun $out/bin/bunx
      runHook postInstall
    '';
  };
}
