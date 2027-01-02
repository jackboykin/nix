{
  config,
  lib,
  pkgs,
  ...
}: {
  environment.systemPackages = [pkgs.luft];

  sops.secrets.chomps = {};

  system.start = "install -d -m 700 /var/lib/luft\n";

  launchd.daemons.luft = {
    command = [
      "${lib.getExe pkgs.luft}"
      "-group"
      "admin"
      "-key"
      config.sops.secrets.chomps.path
      "daemon"
    ];
    more.KeepAlive = true;
  };
}
