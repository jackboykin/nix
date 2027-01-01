{pkgs, ...}: let
  inherit (pkgs) tailscale;
  port = 41641;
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

  environment.systemPackages = [pkgs.mtr];
  security.wrappers.mtr-packet = {
    source = "${pkgs.mtr}/bin/mtr-packet";
    capabilities = "cap_net_raw+p";
  };

  environment.etc."resolv.conf".text = ''
    nameserver fd2c:523a:fee1::1
    nameserver 192.168.1.161
    options edns0 trust-ad
  '';

  boot.kernelModules = ["tun"];
  system.daemons = [tailscale];
  networking.firewall.allowedUDPPorts = [port];
  systemd.services.tailscaled-set = {
    description = "Settings tailscale keeps to itself";
    after = ["tailscaled.service"];
    wants = ["tailscaled.service"];
    wantedBy = ["tailscaled.service"];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${tailscale}/bin/tailscale set --accept-dns=false";
    };
  };
  systemd.services.tailscaled = {
    wantedBy = ["multi-user.target"];
    after = ["network-online.target"];
    wants = ["network-online.target"];
    path = with pkgs; [getent iproute2 kmod procps];
    stopIfChanged = false;
    environment = {
      PORT = toString port;
      FLAGS = "--tun tailscale0";
    };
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
}
