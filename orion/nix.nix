_: {
  nix.settings = {
    experimental-features = [
      "cgroups"
      "auto-allocate-uids"
    ];
    use-cgroups = true;
    auto-allocate-uids = true;
    allowed-users = ["@wheel"];
    cores = 16;
  };

  systemd = {
    slices."nix-daemon".sliceConfig.MemoryMax = "28G";
    services.nix-daemon.serviceConfig = {
      Slice = "nix-daemon.slice";
      OOMScoreAdjust = 1000;
    };
  };
}
