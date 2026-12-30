{
  config,
  lib,
  pkgs,
  ...
}: {
  launchd.user.agents = {
    syncthing.serviceConfig = {
      ProgramArguments = [(lib.getExe pkgs.syncthing) "serve" "--no-browser"];
      KeepAlive = true;
      RunAtLoad = true;
    };

    syncthing-settings = {
      script = "exec ${lib.getExe config.services.syncthing.configure} \"$HOME/Library/Application Support/Syncthing/config.xml\"";
      serviceConfig.RunAtLoad = true;
    };
  };
}
