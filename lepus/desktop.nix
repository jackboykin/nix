_: {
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
