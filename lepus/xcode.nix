{lib, ...}: let
  developer = "/Applications/Xcode.app/Contents/Developer";

  xcode = builtins.toFile "xcode.sh" ''
    export DEVELOPER_DIR=${developer}
    export SDKROOT=${developer}/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk
    export CC=clang CXX=clang++ RANLIB=ranlib STRIP=strip
    export PATH=$PATH:${developer}/Toolchains/XcodeDefault.xctoolchain/usr/bin:/usr/bin

    findLibraries() {
      addToSearchPath CPATH "$1/include"
      addToSearchPath LIBRARY_PATH "$1/lib"
    }
    addEnvHooks "$targetOffset" findLibraries
  '';
in {
  homebrew.masApps.Xcode = 497799835;

  nixpkgs.overlays = lib.mkAfter [
    (final: _: {
      tune = lib.genAttrs ["CFLAGS" "CXXFLAGS"] (_: "-mcpu=apple-m5 -fstack-protector-strong");
      llvmStdenv = final.stdenvNoCC.override {
        extraNativeBuildInputs = [xcode];
        extraBuildInputs = [];
      };
    })
  ];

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
