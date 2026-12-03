{
  lib,
  pkgs,
  ...
}: {
  users.users.jack.packages = [pkgs.rex];

  programs.ssh.extraConfig = lib.mkBefore "Include ${pkgs.rex}/share/rex/ssh_config.d/50-rex.conf\n";
}
