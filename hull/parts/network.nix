{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) types;
  cfg = config.networking;
  inherit (cfg) firewall;
  nft = lib.getExe pkgs.nftables;

  opt = type: default: lib.mkOption {inherit type default;};
  ports = opt (types.listOf types.port) [];
  set = list: "{ ${lib.concatMapStringsSep ", " toString list} }";
  allow = match: protocol: list: lib.optionalString (list != []) "${match}${protocol} dport ${set list} accept";

  rules = pkgs.writeText "firewall.nft" ''
    table inet hull
    delete table inet hull
    table inet hull {
      chain input {
        type filter hook input priority filter; policy drop;

        iifname lo accept
        icmp type echo-request accept
        icmpv6 type != { nd-redirect, 139 } accept
        ct state vmap { established : accept, related : accept, invalid : drop }
        ip6 daddr fe80::/64 udp dport 546 accept

        ${allow "" "tcp" firewall.allowedTCPPorts}
        ${allow "" "udp" firewall.allowedUDPPorts}
        ${lib.concatStringsSep "\n    " (
      lib.mapAttrsToList (name: on: allow "iifname ${name} " "tcp" on.allowedTCPPorts) firewall.interfaces
    )}
      }
    }
  '';
in {
  options.networking = {
    hostName = opt types.str "";
    networks = opt (types.attrsOf types.lines) {};
    firewall = {
      allowedTCPPorts = ports;
      allowedUDPPorts = ports;
      interfaces = opt (types.attrsOf (types.submodule {options.allowedTCPPorts = ports;})) {};
    };
  };

  config = {
    environment = {
      etc =
        {
          hostname.text = "${cfg.hostName}\n";
          hosts.text = ''
            127.0.0.1 localhost
            ::1 localhost
            127.0.0.2 ${cfg.hostName}
          '';
          services.source = "${pkgs.iana-etc}/etc/services";
          protocols.source = "${pkgs.iana-etc}/etc/protocols";
        }
        // lib.mapAttrs' (name: text: lib.nameValuePair "systemd/network/${name}.network" {inherit text;}) cfg.networks;
      corePackages = with pkgs; [host hostname iproute2 iputils];
    };

    boot.kernel.sysctl."net.ipv4.ping_group_range" = "0 2147483647";
    users.users.systemd-network = {};

    systemd = {
      additionalUpstreamSystemUnits = [
        "systemd-networkd.service"
        "systemd-networkd.socket"
        "systemd-networkd-persistent-storage.service"
      ];
      sockets.systemd-networkd.wantedBy = ["sockets.target"];
      services = {
        systemd-networkd = {
          wantedBy = ["multi-user.target"];
          aliases = ["dbus-org.freedesktop.network1.service"];
          reloadTriggers = lib.mapAttrsToList (name: _: config.environment.etc."systemd/network/${name}.network".source) cfg.networks;
          notSocketActivated = true;
          stopIfChanged = false;
        };
        firewall = {
          description = "Firewall";
          wantedBy = ["sysinit.target"];
          before = ["network-pre.target" "sysinit.target" "shutdown.target"];
          wants = ["network-pre.target"];
          conflicts = ["shutdown.target"];
          reloadIfChanged = true;
          unitConfig.DefaultDependencies = false;
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${nft} -f ${rules}";
            ExecReload = "${nft} -f ${rules}";
          };
        };
      };
    };
  };
}
