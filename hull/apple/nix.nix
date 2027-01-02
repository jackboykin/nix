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
    nix.settings = {
      build-users-group = "nixbld";
      sandbox-fallback = false;
    };

    environment = {
      systemPackages = [pkgs.nix];
      etc."nix/nix.conf".source = pkgs.runCommand "nix.conf" {nativeBuildInputs = [pkgs.nix];} ''
        cp ${pkgs.writeText "nix.conf" (
          lib.concatLines (lib.mapAttrsToList (name: setting: "${name} = ${value setting}") cfg.settings) + cfg.extraOptions
        )} $out
        mkdir conf; grep -v include $out >conf/nix.conf
        if NIX_CONF_DIR=$PWD/conf NIX_REMOTE=$PWD nix config show 2>&1 >/dev/null | grep -i 'unknown setting'; then exit 1; fi
      '';
    };

    launchd.daemons.nix-daemon = {
      command = ["${pkgs.nix}/bin/nix-daemon"];
      more = {
        KeepAlive = true;
        LowPriorityIO = false;
        ProcessType = "Standard";
        SoftResourceLimits.NumberOfFiles = 1048576;
        EnvironmentVariables = {
          OBJC_DISABLE_INITIALIZE_FORK_SAFETY = "YES";
          SETTINGS = "${config.environment.etc."nix/nix.conf".source}"; # other settings are another job, so they start it anew
        };
      };
    };

    system.activate = lib.mkAfter ''
      for try in $(seq 1 40); do ! "$new/sw/bin/nix-store" --store daemon -q --hash "$new" >/dev/null 2>&1 || break; [ $try != 40 ] || say "nix-daemon does not answer"; sleep .5; done
    '';
  };
}
