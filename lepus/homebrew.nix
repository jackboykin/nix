{
  config,
  inputs,
  ...
}: {
  imports = [inputs.nix-homebrew.darwinModules.nix-homebrew];

  nix-homebrew = {
    enable = true;
    user = config.system.primaryUser;
    mutableTaps = false;
    taps = {
      "homebrew/homebrew-core" = inputs.homebrew-core;
      "homebrew/homebrew-cask" = inputs.homebrew-cask;
    };
    extraEnv = {
      HOMEBREW_NO_ANALYTICS = "1";
      HOMEBREW_NO_ENV_HINTS = "1";
    };
    enableBashIntegration = false;
    enableFishIntegration = false;
    enableZshIntegration = false;
  };

  homebrew = {
    enable = true;
    brews = ["mas"];
    casks = [
      "spotify"
      "tailscale-app"
      "obsidian"
      "bramble"
      "tinycast"
      "zed@preview"
    ];
    masApps = {
      Xcode = 497799835;
      wBlock = 6746388723;
    };
    taps = builtins.attrNames config.nix-homebrew.taps;
    onActivation = {
      cleanup = "zap";
      upgrade = true;
    };
  };

  system.activationScripts.extraActivation.text = ''
    if [ -d /Applications/Xcode.app ]; then
      xcodebuild -license accept
      xcodebuild -runFirstLaunch
    elif ! xcode-select -p >/dev/null 2>&1; then
      flag=/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
      touch "$flag"
      softwareupdate -i "$(softwareupdate -l | sed -n 's/^\* Label: \(Command Line Tools.*\)$/\1/p' | tail -1)"
      rm "$flag"
    fi
  '';
}
