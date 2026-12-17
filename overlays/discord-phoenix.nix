{
  pin,
  phoenix-patcher,
}: final: prev: let
  inherit (prev) lib;

  icon = final.fetchurl {
    url = "https://raw.githubusercontent.com/flathub/com.discordapp.Discord/4990e23f9a204d75e1f587e6dfd48bc658de4a99/com.discordapp.Discord.svg";
    hash = "sha256-do8ScsUyykDp3ti+FcR95HXglNgvHncbTXMPc5d0aRg=";
  };

  desktop = final.makeDesktopItem {
    name = "com.discord.libdiscord";
    desktopName = "Discord";
    exec = "discord-phoenix";
    icon = "discord";
    categories = ["Network" "InstantMessaging"];
  };

  gst = with final.gst_all_1; [
    gstreamer
    gst-plugins-base
    gst-plugins-good
    gst-plugins-bad
    gst-libav
  ];
in {
  discord-phoenix = final.stdenvNoCC.mkDerivation {
    pname = "discord-phoenix";
    inherit (pin) version;

    src = final.fetchurl {inherit (pin) url hash;};

    dontUnpack = true;
    dontConfigure = true;

    nativeBuildInputs = [final.nodejs final.autoPatchelfHook final.makeBinaryWrapper];
    buildInputs = with final; [
      stdenv.cc.cc.lib
      alsa-lib
      at-spi2-atk
      cairo
      cups
      dbus
      expat
      glib
      libgbm
      libpulseaudio
      libx11
      libxcomposite
      libxdamage
      libxext
      libxfixes
      libxkbcommon
      libxrandr
      libxcb
      nspr
      nss
      pango
      systemd
    ];
    appendRunpaths = [
      (lib.makeLibraryPath (with final; [
        stdenv.cc.cc
        fontconfig
        gst_all_1.gstreamer
        gst_all_1.gst-plugins-base
        gst_all_1.gst-plugins-bad
        libGL
        libva
        pipewire
        vulkan-loader
        wayland
      ]))
    ];
    patchelfFlags = ["--force-rpath"];
    dontStrip = true;

    buildPhase = ''
      runHook preBuild
      node ${phoenix-patcher}/scripts/patchDesktop.ts --input $src --output app
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir $out
      cp -r app $out/libexec
      install -Dm444 -t $out/share/applications ${desktop}/share/applications/*
      install -Dm444 ${icon} $out/share/icons/hicolor/scalable/apps/discord.svg
      mkdir -p $out/bin
      makeBinaryWrapper $out/libexec/bin/discord-phoenix $out/bin/discord-phoenix \
        --add-flags "--secrets file" \
        --set GST_PLUGIN_SYSTEM_PATH_1_0 ${lib.makeSearchPathOutput "lib" "lib/gstreamer-1.0" gst}
      runHook postInstall
    '';

    meta.mainProgram = "discord-phoenix";
  };
}
