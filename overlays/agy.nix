pin: final: _: let
  hosts = {
    linux = {
      nativeBuildInputs = [final.autoPatchelfHook final.makeBinaryWrapper];
      dontStrip = true;
    };
    darwin = {
      nativeBuildInputs = [final.makeBinaryWrapper];
      dontFixup = true;
    };
  };
in {
  agy = final.stdenvNoCC.mkDerivation (hosts.${final.stdenv.hostPlatform.parsed.kernel.name}
    // {
      pname = "agy";
      inherit (pin) version;

      src = final.fetchurl {inherit (pin) url hash;};

      sourceRoot = ".";

      installPhase = ''
        runHook preInstall
        install -Dm755 antigravity $out/libexec/agy
        makeBinaryWrapper $out/libexec/agy $out/bin/agy --set AGY_CLI_FORCE_FILE_TOKEN_STORAGE 1
        runHook postInstall
      '';

      doInstallCheck = true;
      nativeInstallCheckInputs = [final.versionCheckHook];

      meta.mainProgram = "agy";
    });
}
