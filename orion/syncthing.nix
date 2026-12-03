{config, ...}: {
  services.syncthing = {
    enable = true;
    user = "jack";
    group = "users";
    dataDir = config.users.users.jack.home;
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [22000];
}
