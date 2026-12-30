{
  config,
  lib,
  pkgs,
  ...
}: {
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [22000];
  users.users.jack.packages = [pkgs.syncthing];

  systemd.user.services = {
    syncthing = {
      description = "Files kept the same on every machine";
      wantedBy = ["default.target"];
      unitConfig.ConditionUser = "jack";
      serviceConfig = {
        ExecStart = "${lib.getExe pkgs.syncthing} serve --no-browser --config=%h/.config/syncthing --data=%h/.config/syncthing";
        Environment = ["STNORESTART=yes" "STNOUPGRADE=yes"];
        Restart = "on-failure";
        SuccessExitStatus = "3 4";
        RestartForceExitStatus = "3 4";
      };
    };
    syncthing-settings = {
      description = "Settings syncthing takes over its own api";
      wantedBy = ["syncthing.service"];
      after = ["syncthing.service"];
      unitConfig.ConditionUser = "jack";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${lib.getExe config.services.syncthing.configure} %h/.config/syncthing/config.xml";
      };
    };
  };
}
