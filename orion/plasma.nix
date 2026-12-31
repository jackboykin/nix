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
    "ksystemstats"
    "ktexteditor"
    "libksysguard"
    "okular"
    "plasma-systemmonitor"
    "spectacle"
    "systemsettings"
  ];

  plasma = session ++ frameworks ++ look ++ apps;

  portals = with pkgs; [xdg-desktop-portal xdg-desktop-portal-gtk];

  # invent.kde.org/plasma/kwin/-/merge_requests/10659; drop once kwin is 6.8.5
  kwin = pkgs.kdePackages.kwin.overrideAttrs (old: {
    patches = (old.patches or []) ++ [../patches/kwin-full-primary-modeset.patch];
  });
in {
  environment = {
    systemPackages =
      map (name: pkgs.kdePackages.${name}) plasma
      ++ (with pkgs.kdePackages; [
        qtbase
        qtimageformats
        qtsvg
        qtwayland
      ])
      ++ portals
      ++ [
        pkgs.xdg-utils
        (pkgs.writeTextDir "share/icons/default/index.theme" "[Icon Theme]\nInherits=breeze_cursors\n")
      ];
    sessionVariables.XDG_CONFIG_DIRS = ["$HOME/.config/kdedefaults"];
    laminix.packages = map (name: "kdePackages.${name}") plasma;
  };

  security.wrappers.kwin_wayland = {
    capabilities = "cap_sys_nice+ep";
    source = "${lib.getBin kwin}/bin/kwin_wayland";
  };

  systemd = {
    services.plasma = {
      description = "Plasma on tty7, in a session of its own";
      after = ["systemd-user-sessions.service" "getty@tty7.service"];
      conflicts = ["getty@tty7.service"];
      environment.XDG_SESSION_TYPE = "wayland";
      serviceConfig = {
        User = "jack";
        PAMName = "login";
        TTYPath = "/dev/tty7";
        TTYReset = true;
        TTYVHangup = true;
        TTYVTDisallocate = true;
        StandardInput = "tty-fail";
        StandardOutput = "journal";
        ExecStartPre = "+${lib.getExe' pkgs.kbd "chvt"} 7";
        ExecStopPost = "+${lib.getExe' pkgs.kbd "chvt"} 1";
        ExecStart = "${lib.getExe pkgs.bash} --login -c 'exec startplasma-wayland'";
        ExecStop = "+${lib.getExe' pkgs.systemd "systemctl"} --user -M jack@ stop graphical-session.target";
      };
    };
    user.packages = portals ++ [pkgs.kdePackages.xdg-desktop-portal-kde];
    user.services = {
      plasma-kwin_wayland = {
        dropin = true;
        serviceConfig.ExecStart = ["" (lib.getExe' pkgs.kdePackages.kwin "kwin_wayland_wrapper")];
      };
      plasma-plasmashell = {
        dropin = true;
        environment.QT_WAYLAND_CLIENT_BUFFER_INTEGRATION = "none";
      };
      plasma-gmenudbusmenuproxy.enable = false;
      plasma-kaccess.enable = false;
      plasma-xembedsniproxy.enable = false;
    };
  };

  castle.links = {
    ".config/ksmserverrc" = pkgs.writeText "ksmserverrc" ''
      [General]
      loginMode=emptySession
    '';
    ".config/xdg-desktop-portal-kderc" = pkgs.writeText "xdg-desktop-portal-kderc" ''
      [KFileDialog Settings]
      Places Icons Auto-resize=false
      Places Icons Static Size=22
    '';
  };

  system.userActivationScripts.ksycoca = ''rm -f "''${XDG_CACHE_HOME:-$HOME/.cache}"/ksycoca*'';
}
