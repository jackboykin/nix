{pkgs, ...}: {
  users.users.jack.packages = [pkgs.fetch];
  castle.links.".config/fetch/logo.txt" = ./fetch-logo.txt;
}
