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
    package = opt types.package pkgs.nix;
    settings = opt (types.attrsOf (types.either atom (types.listOf atom))) {};
    extraOptions = opt types.lines "";
  };

  config = {
    nix.settings = {
      sandbox-fallback = false;
      system-features = ["nixos-test" "benchmark" "big-parallel" "kvm"];
    };

    environment = {
      systemPackages = [cfg.package];
      etc."nix/nix.conf".source = pkgs.runCommand "nix.conf" {nativeBuildInputs = [cfg.package];} ''
        cp ${pkgs.writeText "nix.conf" (
          lib.concatLines (lib.mapAttrsToList (name: setting: "${name} = ${value setting}") cfg.settings) + cfg.extraOptions
        )} $out
        mkdir conf
        grep -v include $out > conf/nix.conf
        if NIX_CONF_DIR=$PWD/conf NIX_REMOTE=$PWD nix config show 2>&1 >/dev/null | grep -i 'unknown setting'; then exit 1; fi
      '';
    };

    systemd = {
      packages = [cfg.package];
      tmpfiles.packages = [cfg.package];
      sockets.nix-daemon.wantedBy = ["sockets.target"];
      services.nix-daemon = {
        path = [cfg.package pkgs.openssh];
        environment.CURL_CA_BUNDLE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
        restartTriggers = [config.environment.etc."nix/nix.conf".source];
        stopIfChanged = false;
      };
    };
  };
}
