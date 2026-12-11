{pkgs, ...}: {
  users.users.jack.packages = [pkgs.writ];
  environment.etc."writ/signers".source = ../keys/psigs.pub;
}
