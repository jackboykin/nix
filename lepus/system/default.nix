_: {
  imports = [
    ../../system
    ./base.nix
    ./nix.nix
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";

  networking = {
    hostName = "lepus";
    computerName = "lepus";
    localHostName = "lepus";
  };

  system = {
    primaryUser = "jack";
    stateVersion = 7;
  };
}
