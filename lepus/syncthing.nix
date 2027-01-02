{
  config,
  lib,
  pkgs,
  ...
}: {
  launchd.agents = {
    syncthing = {
      command = [(lib.getExe pkgs.syncthing) "serve" "--no-browser"];
      more.KeepAlive = true;
    };

    syncthing-settings.script = "exec ${lib.getExe config.services.syncthing.configure} \"$HOME/Library/Application Support/Syncthing/config.xml\"";
  };
}
