{
  config,
  pkgs,
  ...
}: {
  users.users.jack.packages = [
    (pkgs.writeShellScriptBin "ika" ''exec ${config.users.users.jack.home}/scri/ika/ika "$@"'')
  ];
}
