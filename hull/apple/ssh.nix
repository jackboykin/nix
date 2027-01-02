{
  config,
  lib,
  opt,
  ...
}: let
  inherit (lib) types;
  cfg = config.programs.ssh;
in {
  options.programs.ssh = {
    extraConfig = opt types.lines "";
    knownHosts = opt (types.attrsOf (types.submodule {
      options = {
        hostNames = opt (types.listOf types.str) [];
        publicKey = lib.mkOption {type = types.str;};
      };
    })) {};
  };

  # Apple's own file includes what is in this directory
  config.environment.etc = {
    "ssh/ssh_known_hosts".text = lib.concatMapStrings (host: "${lib.concatStringsSep "," host.hostNames} ${host.publicKey}\n") (
      lib.attrValues cfg.knownHosts
    );
    "ssh/ssh_config.d/100-scri.conf".text = cfg.extraConfig;
  };
}
