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
  options = {
    programs.ssh = {
      extraConfig = opt types.lines "";
      knownHosts = opt (types.attrsOf (types.submodule {
        options = {
          hostNames = opt (types.listOf types.str) [];
          publicKey = lib.mkOption {type = types.str;};
        };
      })) {};
    };
    services.openssh = {
      enable = opt types.bool false;
      generateHostKeys = opt types.bool false;
      hostKeys = opt (types.listOf types.raw) [];
    };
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
        Include ${pkgs.systemd}/lib/systemd/ssh_config.d/20-systemd-ssh-proxy.conf
      '';
    };
  };
}
