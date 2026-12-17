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
    mutableUsers = false;
    users.jack = {
      isNormalUser = true;
      linger = true;
      description = "jack";
      shell = pkgs.nushell;
      hashedPasswordFile = config.sops.secrets.user-password.path;
      extraGroups = [
        "wheel"
        "video"
      ];
      packages = with pkgs; [
        discord-phoenix
        little-arms
        obsidian

        bc
        bubblewrap
        ffmpeg-release
        pciutils
        psmisc
        strace
        unzip
        wl-clipboard

        clang-release
        clang-tools-release
        gdb
        patchelf
        valgrind

        tcpdump
        whois
        wireshark-cli
      ];
    };
  };

  services.userborn.enable = true;
  sops.secrets.user-password.neededForUsers = true;

  castle.dirs = builtins.attrValues userDirs;

  claude.memory = {
    hark = "Projects/hark";
    stel = "Projects/stel";
  };
  castle.links = {
    ".config/user-dirs.conf" = pkgs.writeText "user-dirs.conf" "enabled=False\n";

    ".config/user-dirs.dirs" =
      pkgs.writeText "user-dirs.dirs"
      (lib.concatLines (lib.mapAttrsToList
        (key: dir: ''XDG_${key}_DIR="${home}/${dir}"'')
        userDirs));
  };

  system.userActivationScripts.castle = ''
    if [ "$HOME" = ${home} ]; then
      ${config.castle.apply}
    fi
  '';

  networking.hostName = "orion";
  system.stateVersion = "26.05";
}
