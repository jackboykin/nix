_: {
  networking = {
    useDHCP = false;
    nftables.enable = true;
    firewall.checkReversePath = false;
    resolvconf.enable = false;
  };

  systemd.network = {
    enable = true;
    wait-online.enable = false;
    networks."10-wired" = {
      matchConfig.Name = "enp16s0";
      networkConfig = {
        DHCP = "yes";
        IPv6PrivacyExtensions = "yes";
      };
      dhcpV4Config.UseDNS = false;
      dhcpV6Config.UseDNS = false;
      ipv6AcceptRAConfig.UseDNS = false;
    };
  };

  programs.mtr.enable = true;

  services = {
    tailscale = {
      enable = true;
      openFirewall = true;
      extraSetFlags = ["--accept-dns=false"];
    };

    resolved.enable = false;
  };

  environment.etc."resolv.conf".text = ''
    nameserver fd2c:523a:fee1::1
    nameserver 192.168.1.161
    options edns0 trust-ad
  '';

  boot.kernelModules = ["tun"];
  systemd.services.tailscaled.serviceConfig = {
    CapabilityBoundingSet = ["CAP_NET_ADMIN" "CAP_NET_RAW"];
    NoNewPrivileges = true;
    LockPersonality = true;
    MemoryDenyWriteExecute = true;
    DeviceAllow = ["/dev/net/tun rw"];
    InaccessiblePaths = ["/var/lib/sops-nix" "/nix/var/nix/daemon-socket"];
    ProtectControlGroups = true;
    ProtectHome = true;
    ProtectKernelTunables = true;
    ProtectSystem = "strict";
    RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_NETLINK" "AF_UNIX"];
    RestrictNamespaces = true;
    RestrictRealtime = true;
    RestrictSUIDSGID = true;
    SystemCallArchitectures = "native";
  };
}
