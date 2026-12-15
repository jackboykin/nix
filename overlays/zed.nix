pin: final: prev: {
  zed-editor = final.stdenvNoCC.mkDerivation {
    pname = "zed-editor";
    inherit (pin) version;

    src = final.fetchurl {inherit (pin) url hash;};

    nativeBuildInputs = [final.autoPatchelfHook final.makeBinaryWrapper];
    buildInputs = with final; [stdenv.cc.cc.lib alsa-lib glib libxkbcommon libx11 libxcb];

    runtimeDependencies = [final.libGL final.vulkan-loader final.wayland];

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      mkdir $out
      cp -r bin libexec share $out
      runHook postInstall
    '';

    postFixup = ''
      wrapProgram $out/libexec/zed-editor \
        --set ZED_UPDATE_EXPLANATION "Zed is managed by Nix." \
        --suffix PATH : ${prev.lib.makeBinPath [final.nodejs]}
    '';
  };
}
