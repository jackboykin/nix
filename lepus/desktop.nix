{
  system.defaults = {
    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark";
      InitialKeyRepeat = 15;
      KeyRepeat = 2;
      NSAutomaticCapitalizationEnabled = false;
      NSAutomaticPeriodSubstitutionEnabled = false;
      NSAutomaticSpellingCorrectionEnabled = false;
      NSWindowShouldDragOnGesture = true;
    };
    "com.apple.WindowManager".EnableTiledWindowMargins = false;
    "com.apple.finder".AppleShowAllFiles = true;
    "com.apple.universalaccess".SidecarTouchInputDisabled = true;
    "com.apple.dock" = {
      autohide = true;
      show-recents = false;
      autohide-delay = 0.0;
      autohide-time-modifier = 0.25;
    };
  };
}
