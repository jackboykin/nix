{
  config,
  lib,
  ...
}: let
  inherit (config.users.users.jack) home;
  inherit (config.networking) hostName;

  hosts = import ../hosts.nix;

  devices = lib.mapAttrs (_: host: {
    id = host.syncthing;
    addresses = ["tcp://${host.address}:22000"];
  }) (lib.filterAttrs (_: host: host ? syncthing) hosts);
  computers = lib.remove hostName (lib.attrNames (lib.filterAttrs (_: host: host ? class) hosts));

  kept = {
    type = "trashcan";
    params.cleanoutDays = "30";
  };
in {
  services.syncthing.settings = {
    options = {
      globalAnnounceEnabled = false;
      localAnnounceEnabled = false;
      relaysEnabled = false;
      natEnabled = false;
      urAccepted = -1;
    };

    devices = removeAttrs devices [hostName];

    folders = {
      ago = {
        path = "${home}/.local/share/ago";
        devices = computers;
      };
      core = {
        path = "${home}/core";
        devices = computers ++ ["aether"];
        versioning = kept;
        ignorePatterns = [
          "(?d).DS_Store"
          ".obsidian/workspace.json"
          ".obsidian/workspace-mobile.json"
        ];
      };
    };
  };
}
