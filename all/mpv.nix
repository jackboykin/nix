{
  lib,
  pkgs,
  ...
}: let
  inherit (import ../theme.nix) fonts;
  inherit (pkgs.stdenv.hostPlatform) isDarwin;

  mpris = pkgs.mpvScripts.mpris.override {
    mpv-unwrapped = pkgs.mpv-release;
    ffmpeg = pkgs.ffmpeg-release;
  };

  uosc = pkgs.mpvScripts.uosc.overrideAttrs (o: {
    postInstall = ''
      mkdir $out/share/mpv/scripts/uosc/bin
      ln -s ${o.tools}/bin/ziggy $out/share/mpv/scripts/uosc/bin/ziggy-${
        if isDarwin
        then "darwin"
        else "linux"
      }
    '';
  });

  toConf = settings:
    lib.concatStringsSep "\n" (lib.mapAttrsToList
      (k: v: "${k}=${
        if lib.isBool v
        then
          if v
          then "yes"
          else "no"
        else toString v
      }")
      settings)
    + "\n";

  host =
    if isDarwin
    then {
      hwdec = "videotoolbox";
      target-colorspace-hint = true;
      target-contrast = "inf";
    }
    else {
      hwdec = "vulkan";
      target-contrast = 3000;
      osd-font = fonts.sans;
      sub-font = fonts.sans;
    };
in {
  environment.systemPackages = [pkgs.mpv-release];

  castle.links.".config/mpv" = pkgs.linkFarm "mpv-config" ({
      "mpv.conf" = pkgs.writeText "mpv.conf" (toConf ({
            profile = "high-quality";
            geometry = "60%";
            volume = 80;
            volume-max = 180;
            audio-channels = "stereo";
            osd-bar = false;
            osc = false;
            border = false;
            demuxer-lavf-o = "live_start_index=0";
            force-seekable = true;
            vo = "gpu-next";
            gpu-api = "vulkan";
            cscale = "lanczos";
            video-sync = "display-resample";
            interpolation = "yes";
            cache = true;
            demuxer-max-back-bytes = "100MiB";
            screenshot-format = "png";
            screenshot-png-compression = 3;
          }
          // host)
        + ''
          [chroma-at-output]
          profile-cond=get("height", 0) >= 2 * get("osd-height", 1e9)
          profile-restore=copy
          cscale=bilinear
        '');

      "input.conf" = pkgs.writeText "input.conf" "MBTN_RIGHT cycle pause\n";

      "scripts/uosc" = "${uosc}/share/mpv/scripts/uosc";
      "fonts/uosc_icons.otf" = "${uosc}/share/fonts/opentype/uosc_icons.otf";
      "fonts/uosc_textures.ttf" = "${uosc}/share/fonts/truetype/uosc_textures.ttf";

      "script-opts/uosc.conf" = pkgs.writeText "uosc.conf" (toConf {
        progress = "never";
        controls = "menu,gap,subtitles,audio,video,playlist,chapters,editions,stream-quality,loop-file,speed";
      });
    }
    // lib.optionalAttrs (!isDarwin) {
      "scripts/mpris.so" = "${mpris}/share/mpv/scripts/mpris.so";
    });
}
