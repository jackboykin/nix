{
  config,
  lib,
  pkgs,
  ...
}: {
  environment.systemPackages = [pkgs.luft];

  sops.secrets.chomps = {};

  systemd.services.luft = {
    description = "AirVPN: choose a server and stay on a good one";
    early = true;
    wantedBy = ["multi-user.target"];
    after = ["local-fs.target" "secrets.service"];
    before = ["network-pre.target"];
    wants = ["network-pre.target"];
    serviceConfig = {
      Type = "exec";
      RemainAfterExit = false;
      ExecStart = "${lib.getExe pkgs.luft} -key ${config.sops.secrets.chomps.path} daemon";
      Restart = "always";
      RestartSec = 5;
    };
  };
}
