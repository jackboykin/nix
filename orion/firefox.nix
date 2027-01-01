{
  lib,
  pkgs,
  ...
}: let
  theme = import ../theme.nix;
  profile = "jack";

  fontPrefs = {
    "font.default.x-western" = "sans-serif";
    "font.name.serif.x-western" = "Source Serif 4";
    "font.name.sans-serif.x-western" = theme.fonts.sans;
    "font.name.monospace.x-western" = theme.fonts.mono;
  };
in {
  box.firefox-nightly = {
    package = pkgs.firefox-nightly;
    program = "/usr/lib/firefox/firefox";
    use = ["wayland" "gtk" "gpu" "audio" "fido"];
    rw = [".cache/mozilla" ".config/mozilla" "Downloads"];
    env = ["MOZ_ALLOW_DOWNGRADE" "MOZ_LEGACY_PROFILES"];
    bus = [
      "own=org.mozilla.firefox.*"
      "own=org.mpris.MediaPlayer2.firefox.*"
      "talk=org.freedesktop.Notifications"
      "call=org.freedesktop.portal.Desktop=org.freedesktop.portal.Settings.*"
      "broadcast=org.freedesktop.portal.Desktop=org.freedesktop.portal.Settings.*"
    ];
    net = "host";
    userns = true;
  };

  environment.sessionVariables = {
    MOZ_LEGACY_PROFILES = "1";
    MOZ_ALLOW_DOWNGRADE = "1";
  };

  castle.links = {
    ".config/mozilla/firefox/profiles.ini" = pkgs.writeText "profiles.ini" ''
      [General]
      StartWithLastProfile=1
      Version=2

      [Profile0]
      Default=1
      IsRelative=1
      Name=${profile}
      Path=${profile}
    '';

    ".config/mozilla/firefox/${profile}/user.js" =
      pkgs.writeText "user.js"
      (builtins.readFile ./firefox-prefs.js
        + "\n"
        + lib.concatLines (lib.mapAttrsToList
          (k: v: "user_pref(${builtins.toJSON k}, ${builtins.toJSON v});")
          fontPrefs));
  };
}
