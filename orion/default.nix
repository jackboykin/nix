{
  config,
  lib,
  ...
}: {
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
    ./vesktop.nix
  ];

  system.userActivationScripts.castle = ''
    if [ "$HOME" = ${config.users.users.jack.home} ]; then
      ${config.castle.apply}
    fi
  '';

  claude.settings.extraKnownMarketplaces = {
    ago.source.path = "${config.users.users.jack.home}/Projects/ago";
    quarry.source.path = "${config.users.users.jack.home}/Projects/quarry";
  };

  programs.ssh.extraConfig = lib.mkAfter ''
    Host *
      ControlPath /run/user/%i/ssh-%C
  '';

  networking.hostName = "nixos-orion";
  system.stateVersion = "26.05";
}
