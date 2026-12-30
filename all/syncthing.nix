{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (config.users.users.jack) home;
  inherit (config.networking) hostName;

  hosts = import ../hosts.nix;

  known = lib.mapAttrs (_: host: {
    id = host.syncthing;
    addresses = ["tcp://${host.address}:22000"];
  }) (lib.filterAttrs (_: host: host ? syncthing) hosts);
  computers = lib.remove hostName (lib.attrNames (lib.filterAttrs (_: host: host ? class) hosts));

  kept = {
    type = "trashcan";
    params.cleanoutDays = "30";
  };

  inherit (config.services.syncthing) settings;
  json = pkgs.formats.json {};

  devices =
    lib.mapAttrsToList (name: device: {
      inherit name;
      inherit (device) addresses;
      deviceID = device.id;
    })
    settings.devices;

  folders =
    lib.mapAttrsToList (id: folder:
      removeAttrs folder ["ignorePatterns"]
      // {
        inherit id;
        label = id;
        devices = map (name: {deviceID = settings.devices.${name}.id;}) folder.devices;
      })
    settings.folders;

  ignored = lib.filterAttrs (_: folder: folder ? ignorePatterns) settings.folders;
  ignores =
    lib.mapAttrsToList (id: folder: let
      body = json.generate "ignores.json" {ignore = folder.ignorePatterns;};
    in "api 'db/ignores?folder=${id}' -X POST -d @${body}")
    ignored;

  configure = pkgs.writeShellApplication {
    name = "syncthing-configure";
    runtimeInputs = with pkgs; [coreutils curl jq libxml2];
    text = ''
      config=$1
      until key=$(xmllint --xpath 'string(configuration/gui/apikey)' "$config" 2>/dev/null) && [ -n "$key" ]; do
        sleep 1
      done
      address=$(xmllint --xpath 'string(configuration/gui/address)' "$config")

      api() {
        printf 'header = "X-API-Key: %s"\n' "$key" \
          | curl -K - -sSf --retry 60 --retry-delay 1 --retry-all-errors "http://$address/rest/$1" "''${@:2}"
      }

      prune() {
        api "config/$1" | jq -r --argjson keep "$3" ".[].$2 | select(IN(\$keep[]) | not)" \
          | while read -r id; do api "config/$1/$id" -X DELETE; done
      }

      me=$(api system/status | jq -r .myID)
      api config/devices -X PUT -d @${json.generate "devices.json" devices}
      api "config/devices/$me" -X PATCH -d '{"name":"${config.networking.hostName}"}'
      api config/folders -X PUT -d @${json.generate "folders.json" folders}
      prune folders id '${builtins.toJSON (lib.attrNames settings.folders)}'
      prune devices deviceID "$(jq -nc --arg me "$me" '[$me] + ${builtins.toJSON (map (d: d.deviceID) devices)}')"
      api config/options -X PATCH -d @${json.generate "options.json" settings.options}
      ${lib.concatLines ignores}
      if api config/restart-required | jq -e .requiresRestart >/dev/null; then
        api system/restart -X POST
      fi
    '';
  };
in {
  options.services.syncthing = {
    settings = lib.mkOption {inherit (json) type;};
    configure = lib.mkOption {type = lib.types.package;};
  };

  config.services.syncthing = {
    inherit configure;
    settings = {
      options = {
        globalAnnounceEnabled = false;
        localAnnounceEnabled = false;
        relaysEnabled = false;
        natEnabled = false;
        urAccepted = -1;
      };

      devices = removeAttrs known [hostName];

      folders = {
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
  };
}
