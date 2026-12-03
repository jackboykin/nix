pin: final: prev: let
  inherit (prev) lib;

  hosts = {
    linux = {
      src = final.fetchurl {inherit (pin) url hash;};

      nativeBuildInputs = [final.autoPatchelfHook final.makeBinaryWrapper];
      buildInputs = with final; [stdenv.cc.cc.lib alsa-lib glib libxkbcommon libx11 libxcb];

      runtimeDependencies = [final.libGL final.vulkan-loader final.wayland];

      installPhase = ''
        runHook preInstall
        mkdir $out
        cp -r bin libexec share $out
        runHook postInstall
      '';

      postFixup = ''
        wrapProgram $out/libexec/zed-editor \
          --set ZED_UPDATE_EXPLANATION "Zed is managed by Nix." \
          --suffix PATH : ${lib.makeBinPath [final.nodejs]}
      '';
    };
    darwin = {
      src = final.verify.developerId pin {
        team = "MQ55VZLNZQ";
        paths = ["*.app"];
      };

      sourceRoot = ".";

      nativeBuildInputs = [final._7zz final.makeBinaryWrapper];

      dontFixup = true;

      installPhase = ''
        runHook preInstall
        app=$(echo *.app)
        mkdir -p $out/Applications
        cp -R "$app" $out/Applications
        makeWrapper "$out/Applications/$app/Contents/MacOS/cli" $out/bin/zed
        runHook postInstall
      '';

      meta.mainProgram = "zed";
    };
  };
  host = hosts.${final.stdenv.hostPlatform.parsed.kernel.name};
in {
  zed-editor = final.stdenvNoCC.mkDerivation (host
    // {
      pname = "zed-editor";
      inherit (pin) version;

      dontConfigure = true;
      dontBuild = true;
    });
}
