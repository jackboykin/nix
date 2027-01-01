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
      "/opt/homebrew/bin"
    ];
    env = lib.filterAttrs (_: v: lib.isString v && !lib.hasInfix "$" v) config.environment.variables;

    autoload."20-lepus" = pkgs.writeText "lepus.nu" ''
      alias winnow = sudo launchctl kickstart system/org.nixos.winnow
    '';
  };
}
