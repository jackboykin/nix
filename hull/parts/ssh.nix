{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  cfg = config.programs.ssh;
  known = host: "${lib.concatStringsSep "," host.hostNames} ${host.publicKey}";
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

  config.environment = {
    systemPackages = [pkgs.openssh];
    etc = {
      "ssh/ssh_known_hosts".text = lib.concatMapStrings (host: "${known host}\n") (
        lib.attrValues cfg.knownHosts
      );
      "ssh/ssh_config".text = ''
        ${cfg.extraConfig}
        Host *
          GlobalKnownHostsFile /etc/ssh/ssh_known_hosts
      '';
    };
  };
}
