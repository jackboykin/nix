{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  cfg = config.nix;
  atom = types.oneOf [types.bool types.int types.str types.path];
  value = value:
    if lib.isBool value
    then lib.boolToString value
    else toString value;
in {
  options.nix = {
    settings = opt (types.attrsOf (types.either atom (types.listOf atom))) {};
    extraOptions = opt types.lines "";
  };

  config = {
    nix.settings.sandbox-fallback = false;

    environment = {
      systemPackages = [pkgs.nix];
      etc."nix/nix.conf".source = pkgs.runCommand "nix.conf" {nativeBuildInputs = [pkgs.nix];} ''
        cp ${pkgs.writeText "nix.conf" (
          lib.concatLines (lib.mapAttrsToList (name: setting: "${name} = ${value setting}") cfg.settings) + cfg.extraOptions
        )} $out
        mkdir conf store
        NIX_CONF_DIR=$PWD/conf nix --extra-experimental-features nix-command store info --store "local?real=$PWD/store"
        if [ ! -e /nix/var/nix/db/db.sqlite ]; then
          echo "this nix keeps its database elsewhere, and would take the store for garbage" >&2
          exit 1
        fi
        grep -v include $out > conf/nix.conf
        if NIX_CONF_DIR=$PWD/conf NIX_REMOTE=$PWD nix config show 2>&1 >/dev/null | grep -i 'unknown setting'; then exit 1; fi
      '';
    };

    systemd = {
      sockets.nix-daemon.wantedBy = ["sockets.target"];
      services.nix-daemon.restartTriggers = [config.environment.etc."nix/nix.conf".source];
    };
  };
}
