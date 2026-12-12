{pkgs, ...}: let
  prune = pkgs.writeShellScript "defaults-prune" ''
    keys() {
      sed -nE "s/^(.*)defaults write ('[^']*'|[^ ']+) ('[^']*'|[^ ']+) .*/\1defaults delete \2 \3/p" "$1" | sort -u
    }
    while IFS= read -r cmd; do
      echo >&2 "$cmd"
      eval "$cmd" || true
      [[ $cmd == *com.apple.dock* ]] && dock=1
    done < <(comm -23 <(keys "$1") <(keys "$2"))
    [[ -z ''${dock-} ]] || killall Dock || true
  '';
in {
  system.activationScripts.preActivation.text = ''
    [ -e /run/current-system/activate ] && ${prune} /run/current-system/activate "$systemConfig/activate"
  '';

  system.defaults = {
    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark";
      InitialKeyRepeat = 15;
      KeyRepeat = 1;
      NSWindowShouldDragOnGesture = true;
    };
    CustomUserPreferences.NSGlobalDomain.AppleActionOnDoubleClick = "Fill";
    WindowManager.EnableTiledWindowMargins = false;
    finder = {
      AppleShowAllFiles = true;
      FXPreferredViewStyle = "Nlsv";
    };
    dock = {
      tilesize = 56;
      show-recents = false;
      persistent-others = [];
      persistent-apps = [
        "/System/Applications/Apps.app"
        "/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app"
        "/System/Applications/Messages.app"
        "/Applications/Spotify.app"
        "/System/Applications/Mail.app"
        "/System/Applications/Maps.app"
        "/System/Applications/Photos.app"
        "/System/Applications/Calendar.app"
        "/System/Applications/Reminders.app"
        "/System/Applications/Notes.app"
        "/Applications/Obsidian.app"
        "/System/Applications/TV.app"
        "/System/Applications/App Store.app"
        "/System/Applications/System Settings.app"
        "/Applications/Nix Apps/Ghostty.app"
        "/Applications/Rex.app"
        "/Applications/Nix Apps/Zed Preview.app"
        "/Applications/Nix Apps/Bramble.app"
      ];
    };
  };
}
