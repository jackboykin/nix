{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (config.users.users.jack) home;
  userDirs = {
    DESKTOP = "Desktop";
    DOCUMENTS = "Documents";
    DOWNLOAD = "Downloads";
    MUSIC = "Music";
    PICTURES = "Pictures";
    PROJECTS = "Projects";
    PUBLICSHARE = "Public";
    TEMPLATES = "Templates";
    VIDEOS = "Videos";
  };
in {
  users = {
    users.jack = {
      isNormalUser = true;
      linger = true;
      description = "jack";
      shell = pkgs.nushell;
      hashedPassword = config.sops.placeholder.user-password;
      extraGroups = [
        "wheel"
        "video"
      ];
      packages = with pkgs; [
        discord-phoenix
        obsidian

        bc
        bubblewrap
        pciutils
        psmisc
        strace
        unzip
        wl-clipboard

        clang
        gdb
        patchelf
        valgrind

        tcpdump
        wireshark
      ];
    };
  };

  sops.secrets.user-password = {};

  castle.dirs = builtins.attrValues userDirs;

  castle.links = {
    ".config/user-dirs.conf" = pkgs.writeText "user-dirs.conf" "enabled=False\n";

    ".config/user-dirs.dirs" =
      pkgs.writeText "user-dirs.dirs"
      (lib.concatLines (lib.mapAttrsToList
        (key: dir: ''XDG_${key}_DIR="${home}/${dir}"'')
        userDirs));
  };

  systemd.user.services.activation.script = "${config.castle.apply}";

  networking.hostName = "orion";

  environment.usr =
    {"include/X11/extensions/XKBgeom.h" = "${pkgs.libx11.package}/include/X11/extensions/XKBgeom.h";}
    // lib.genAttrs ["bin/python" "bin/python3" "bin/python3-config" "bin/pydoc3"] (
      name: "../lib/python-release/${name}"
    );
}
