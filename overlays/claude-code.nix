pin: final: _: let
  hosts = {
    linux = {
      nativeBuildInputs = [final.autoPatchelfHook final.patchelf final.makeBinaryWrapper];
      runtimeDependencies = [final.alsa-lib];
      patchelfFlags = ["--force-rpath"];
      dontStrip = true;
    };
    darwin = {
      nativeBuildInputs = [final.makeBinaryWrapper];
      dontFixup = true;
    };
  };
  host = hosts.${final.stdenv.hostPlatform.parsed.kernel.name};
in {
  claude-code = final.stdenvNoCC.mkDerivation (host
    // {
      pname = "claude-code";
      inherit (pin) version;

      src = final.verify.pgpManifest pin {
        manifest = "https://downloads.claude.ai/claude-code-releases/${pin.version}/manifest.json";
        key = ../keys/anthropic.asc;
        checksum = ".platforms.\"${baseNameOf (dirOf pin.url)}\".checksum";
      };

      dontUnpack = true;
      dontConfigure = true;
      dontBuild = true;

      installPhase = ''
        runHook preInstall
        install -Dm755 $src $out/libexec/claude
        makeWrapper $out/libexec/claude $out/bin/claude \
          --argv0 claude \
          --set DISABLE_UPDATES 1 \
          --set DISABLE_INSTALLATION_CHECKS 1
        runHook postInstall
      '';

      doInstallCheck = true;
      nativeInstallCheckInputs = [final.versionCheckHook];

      meta.mainProgram = "claude";
    });
}
