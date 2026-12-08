{
  lib,
  pkgs,
  ...
}: let
  session = [
    "kactivitymanagerd"
    "kde-cli-tools"
    "kded"
    "kdeplasma-addons"
    "kglobalacceld"
    "knighttime"
    "kscreen"
    "kscreenlocker"
    "kwallet"
    "kwallet-pam"
    "kwin"
    "libkscreen"
    "milou"
    "plasma-desktop"
    "plasma-pa"
    "plasma-workspace"
    "polkit-kde-agent-1"
    "powerdevil"
    "xdg-desktop-portal-kde"
  ];

  frameworks = [
    "frameworkintegration"
    "kauth"
    "kcmutils"
    "kconfig"
    "kcoreaddons"
    "kguiaddons"
    "kiconthemes"
    "kimageformats"
    "kio"
    "kio-extras"
    "kpackage"
    "kservice"
    "plasma-activities"
    "solid"
  ];

  look = [
    "breeze"
    "breeze-gtk"
    "breeze-icons"
    "kde-gtk-config"
    "libplasma"
    "ocean-sound-theme"
    "plasma-integration"
    "qqc2-breeze-style"
    "qqc2-desktop-style"
  ];

  apps = [
    "ark"
    "dolphin"
    "ffmpegthumbs"
    "gwenview"
    "kate"
    "kdegraphics-thumbnailers"
    "kinfocenter"
    "kmenuedit"
    "konsole"
    "ksystemstats"
    "ktexteditor"
    "libksysguard"
    "okular"
    "plasma-systemmonitor"
    "spectacle"
    "systemsettings"
  ];

  plasma = session ++ frameworks ++ look ++ apps;
  kwallet = {
    enable = true;
    package = pkgs.kdePackages.kwallet-pam;
  };
in {
  environment = {
    systemPackages =
      map (name: pkgs.kdePackages.${name}) plasma
      ++ (with pkgs.kdePackages; [
        qtbase
        qtimageformats
        qtsvg
        qtwayland
      ]);
    pathsToLink = ["/share"];
    sessionVariables.XDG_CONFIG_DIRS = ["$HOME/.config/kdedefaults"];
    laminix.packages = map (name: "kdePackages.${name}") plasma;
  };

  services = {
    displayManager = {
      plasma-login-manager.enable = true;
      sessionPackages = [pkgs.kdePackages.plasma-workspace.sessions];
    };
    accounts-daemon.enable = true;
    udisks2.enable = true;
    upower.enable = true;
  };

  qt.enable = true;

  xdg = {
    icons.fallbackCursorThemes = ["breeze_cursors"];
    portal = {
      enable = true;
      extraPortals = with pkgs; [
        kdePackages.kwallet
        kdePackages.xdg-desktop-portal-kde
        xdg-desktop-portal-gtk
      ];
      configPackages = [pkgs.kdePackages.plasma-workspace];
    };
  };

  security = {
    pam.services = {
      login.kwallet = kwallet;
      kde.kwallet = kwallet;
    };
    wrappers.kwin_wayland = {
      owner = "root";
      group = "root";
      capabilities = "cap_sys_nice+ep";
      source = "${lib.getBin pkgs.kdePackages.kwin}/bin/kwin_wayland";
    };
  };

  systemd = {
    services.accounts-daemon.serviceConfig.PrivateTmp = false;
    user.services = {
      plasma-kwin_wayland = {
        overrideStrategy = "asDropin";
        enableDefaultPath = false;
        serviceConfig.ExecStart = ["" (lib.getExe' pkgs.kdePackages.kwin "kwin_wayland_wrapper")];
      };
      plasma-gmenudbusmenuproxy.enable = false;
      plasma-kaccess.enable = false;
      plasma-xembedsniproxy.enable = false;
    };
  };

  castle.links.".config/xdg-desktop-portal-kderc" = pkgs.writeText "xdg-desktop-portal-kderc" ''
    [KFileDialog Settings]
    Places Icons Auto-resize=false
    Places Icons Static Size=22
  '';

  system.userActivationScripts.ksycoca = ''rm -f "''${XDG_CACHE_HOME:-$HOME/.cache}"/ksycoca*'';
}
