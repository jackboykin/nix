{
  config,
  lib,
  pkgs,
  ...
}: let
  hosts = lib.filterAttrs (_: host: host ? class) (import ../hosts.nix);
  at = host: "${host.address}:7296";
  peers = removeAttrs hosts [config.networking.hostName];
in {
  options.memo.serve = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    readOnly = true;
  };

  config = {
    memo.serve =
      [(lib.getExe pkgs.memo) "serve" (at hosts.${config.networking.hostName})]
      ++ map at (lib.attrValues peers);

    users.users.jack.packages = [pkgs.memo];
  };
}
