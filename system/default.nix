_: {
  imports = [
    ./hardware.nix
    ./stel.nix
    ./base.nix
    ./nix.nix
    ./boot.nix
    ./sysctl.nix
    ./nss.nix
    ./networking.nix
    ./ntp.nix
    ./desktop.nix
    ./audio.nix
    ./fonts.nix
  ];

  networking.hostName = "nixos-orion";
  system.stateVersion = "26.05";
}
