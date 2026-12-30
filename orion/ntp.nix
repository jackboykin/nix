{pkgs, ...}: let
  settings = (pkgs.formats.toml {}).generate "ntpd-rs.toml" {
    observability = {
      log-level = "warn";
      observation-path = "/var/run/ntpd-rs/observe";
    };
    source =
      map (address: {
        mode = "nts";
        inherit address;
      }) [
        "nts.meta.com"
        "time.cloudflare.com"
        "time.web-clock.ca"
        "ntp.quantum5.ca"
        "ntp2.wiktel.com"
        "ptbtime1.ptb.de"
        "time.metrologie.at"
        "nts.netnod.se"
      ];
  };
  checked = pkgs.runCommand "ntpd-rs.toml" {nativeBuildInputs = [pkgs.ntpd-rs];} ''
    ntp-ctl validate --config=${settings}
    ln -s ${settings} $out
  '';
in {
  environment.systemPackages = [pkgs.ntpd-rs];
  users.users.ntpd-rs = {};

  systemd.services = {
    systemd-timedated.environment.SYSTEMD_TIMEDATED_NTP_SERVICES = "ntpd-rs.service";

    ntpd-rs = {
      description = "Network time, authenticated";
      wantedBy = ["multi-user.target"];
      after = ["network-online.target"];
      wants = ["network-online.target"];
      serviceConfig = {
        ExecStart = "${pkgs.ntpd-rs}/bin/ntp-daemon --config=${checked}";
        User = "ntpd-rs";
        Group = "ntpd-rs";
        Type = "notify";
        Environment = ["RUST_LOG=info"];
        RuntimeDirectory = "ntpd-rs";
        Restart = "on-failure";
        RestartSec = "10s";
        AmbientCapabilities = ["CAP_SYS_TIME" "CAP_NET_BIND_SERVICE"];
        CapabilityBoundingSet = ["CAP_SYS_TIME" "CAP_NET_BIND_SERVICE"];
        LockPersonality = true;
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProcSubset = "pid";
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        ProtectSystem = "strict";
        RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX" "AF_NETLINK"];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = ["@system-service" "@resources" "@network-io" "@clock"];
        UMask = "0077";
      };
    };
  };
}
