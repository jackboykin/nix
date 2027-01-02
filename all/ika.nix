{
  pkgs,
  workshop,
  ...
}: let
  program = import ../ika/program.nix workshop {};
in {
  users.users.jack.packages = [(pkgs.linkFarm "ika" {"bin/ika" = program;})];
  castle.links."scri/.git/hooks/pre-commit" = program;
}
