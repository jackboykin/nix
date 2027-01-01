{
  lib,
  pkgs,
  ...
}: {
  environment = {
    etc."xdg/baloofilerc".text = ''
      [Basic Settings]
      Indexing-Enabled=false
    '';
    systemPackages = with pkgs; [
      kde-cli-tools
      kdeplasma-addons
      kscreen
      plasma-desktop
      polkit-kde-agent-1

      breeze-gtk
      kde-gtk-config
      ocean-sound-theme
      qqc2-breeze-style

      ark
      dolphin
      ffmpegthumbs
      gwenview
      kate
      kdegraphics-thumbnailers
      kinfocenter
      kmenuedit
      ksystemstats
      okular
      spectacle

      qtimageformats
      qtwayland
      xdg-desktop-portal-gtk
      xdg-utils
      (writeShellScriptBin "plasma" ''
        case "''${1:-}" in
          start | stop) exec systemctl "$1" plasma ;;
          *) echo "usage: plasma start|stop" >&2 && exit 2 ;;
        esac
      '')
      (writeTextDir "share/icons/default/index.theme" "[Icon Theme]\nInherits=breeze_cursors\n")
    ];
  };

  security.wrappers.kwin_wayland = {
    capabilities = "cap_sys_nice+ep";
    source = "${pkgs.kwin.package}/bin/kwin_wayland";
  };

  systemd = {
    services.plasma = {
      description = "Plasma on tty7, in a session of its own";
      restartIfChanged = false;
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
        ExecStart = "${pkgs.plasma-workspace}/bin/startplasma-wayland";
        ExecStop = "+${lib.getExe' pkgs.systemd "systemctl"} --user -M jack@ stop graphical-session.target";
      };
    };
    user.services = {
      plasma-kwin_wayland = {
        dropin = true;
        serviceConfig.ExecStart = ["" "${pkgs.kwin}/bin/kwin_wayland_wrapper"];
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

  security.polkit = ''
    polkit.addRule(function(action, subject) {
      if (subject.user == "jack" &&
          action.id == "org.freedesktop.systemd1.manage-units" &&
          action.lookup("unit") == "plasma.service") return polkit.Result.YES;
    });
  '';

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

  systemd.user.services.activation.script = ''rm -f "''${XDG_CACHE_HOME:-$HOME/.cache}"/ksycoca*'';
}
