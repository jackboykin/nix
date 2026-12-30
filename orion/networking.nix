_: {
  networking.networks."10-wired" = ''
    [Match]
    Name=enp16s0

    [Network]
    DHCP=yes
    IPv6PrivacyExtensions=yes

    [DHCPv4]
    UseDNS=false

    [DHCPv6]
    UseDNS=false

    [IPv6AcceptRA]
    UseDNS=false
  '';

  programs.mtr.enable = true;

  services.tailscale = {
    enable = true;
    openFirewall = true;
    extraSetFlags = ["--accept-dns=false"];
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
