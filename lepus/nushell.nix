{
  config,
  lib,
  pkgs,
  ...
}: {
  nushell = {
    # launchd starts login shells with a bare environment, so env.nu carries it
    path = [
      "/etc/profiles/per-user/jack/bin"
      "/run/current-system/sw/bin"
      "/nix/var/nix/profiles/default/bin"
    ];
    env = lib.filterAttrs (_: v: lib.isString v && !lib.hasInfix "$" v) config.environment.variables;

    autoloads = [
      (pkgs.writeTextDir "share/nushell/vendor/autoload/20-lepus.nu" ''
        alias np = sudo launchctl kickstart system/org.nixos.nix-prune
      '')
    ];
  };
}
