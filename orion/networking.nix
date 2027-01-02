{pkgs, ...}: let
  inherit (pkgs) tailscale;
in {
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

  environment = {
    systemPackages = [pkgs.mtr tailscale];
    etc."resolv.conf".source = "/run/resolv.conf";
    etc."resolv.lan".text = ''
      nameserver fd2c:523a:fee1::1
      nameserver 192.168.1.161
      options edns0 trust-ad
    '';
  };

  networking.firewall.allowedUDPPorts = [41641];
  systemd = {
    tmpfiles.settings."/run/resolv.conf".C.argument = "/etc/resolv.lan";

    services.tailscaled-set = {
      description = "Settings tailscale keeps to itself";
      after = ["tailscaled.service"];
      wants = ["tailscaled.service"];
      wantedBy = ["tailscaled.service"];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${tailscale}/bin/tailscale set --accept-dns=false";
      };
    };
    services.tailscaled = {
      wantedBy = ["multi-user.target"];
      after = ["network-online.target"];
      wants = ["network-online.target"];
      serviceConfig = {
        Restart = "always";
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
    };
  };
}
