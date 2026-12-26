{
  config,
  lib,
  ...
}: {
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [7296];

  systemd.user.services.memo = {
    description = "Notes kept the same on every machine";
    wantedBy = ["default.target"];
    unitConfig.ConditionUser = "jack";
    serviceConfig = {
      ExecStart = lib.escapeShellArgs config.memo.serve;
      Restart = "always";
      RestartSec = 5;
    };
  };
}
