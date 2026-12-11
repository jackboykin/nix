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

  command = pkgs.writeShellScriptBin "plasma" ''
    case "''${1:-}" in
      "") exec systemctl start plasma ;;
      off) exec systemctl stop plasma ;;
      *) echo "usage: plasma [off]" >&2; exit 2 ;;
    esac
  '';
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
      ++ [command];
    pathsToLink = ["/share"];
    sessionVariables.XDG_CONFIG_DIRS = ["$HOME/.config/kdedefaults"];
    laminix.packages = map (name: "kdePackages.${name}") plasma;
  };

  services = {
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
    polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (subject.user == "jack" &&
            action.id == "org.freedesktop.systemd1.manage-units" &&
            action.lookup("unit") == "plasma.service") return polkit.Result.YES;
      });
    '';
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
