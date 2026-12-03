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
  imports = [
    ./base.nix
    ./nix.nix
    ./hardware.nix
    ./stel.nix
    ./boot.nix
    ./sysctl.nix
    ./nss.nix
    ./networking.nix
    ./ntp.nix
    ./desktop.nix
    ./audio.nix
    ./fonts.nix
    ./box.nix
    ./fetch.nix
    ./firefox.nix
    ./himalaya.nix
    ./konsole.nix
    ./mpv.nix
    ./nushell.nix
    ./perf.nix
    ./rex.nix
    ./run0.nix
    ./spotify.nix
    ./syncthing.nix
    ./vesktop.nix
  ];

  users = {
    mutableUsers = false;
    users.jack = {
      isNormalUser = true;
      description = "jack";
      shell = pkgs.nushell;
      hashedPasswordFile = config.sops.secrets.user-password.path;
      extraGroups = [
        "wheel"
        "video"
      ];
      packages = with pkgs; [
        obsidian
        zed-editor

        bc
        bubblewrap
        ffmpeg-release
        strace
        unzip

        clang-release
        clang-tools-release

        tcpdump
      ];
    };
  };

  services.userborn.enable = true;
  sops.secrets.user-password.neededForUsers = true;

  castle.dirs = builtins.attrValues userDirs;
  castle.links = {
    ".config/user-dirs.conf" = pkgs.writeText "user-dirs.conf" "enabled=False\n";

    ".config/user-dirs.dirs" =
      pkgs.writeText "user-dirs.dirs"
      (lib.concatLines (lib.mapAttrsToList
        (key: dir: ''XDG_${key}_DIR="${home}/${dir}"'')
        userDirs));

    ".config/baloofilerc" = pkgs.writeText "baloofilerc" ''
      [Basic Settings]
      Indexing-Enabled=false
    '';
  };

  system.userActivationScripts.castle = ''
    if [ "$HOME" = ${home} ]; then
      ${config.castle.apply}
    fi
  '';

  claude.settings.extraKnownMarketplaces = {
    ago.source.path = "${home}/Projects/ago";
    quarry.source.path = "${home}/Projects/quarry";
  };

  programs.ssh.extraConfig = lib.mkAfter ''
    Host *
      ControlPath /run/user/%i/ssh-%C
  '';

  networking.hostName = "nixos-orion";
  system.stateVersion = "26.05";
}
