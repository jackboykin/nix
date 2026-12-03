_: {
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
    ./perf.nix
    ./run0.nix
    ./spotify.nix
    ./vesktop.nix
  ];

  networking.hostName = "nixos-orion";
  system.stateVersion = "26.05";
}
