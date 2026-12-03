{
  config,
  lib,
  pkgs,
  ...
}: {
  nushell = {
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
