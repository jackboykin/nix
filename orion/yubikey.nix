{pkgs, ...}: {
  users.users.jack.packages = [pkgs.yubikey-manager];

  services.yubikey-agent.enable = true;
  programs.gnupg.agent.pinentryPackage = pkgs.pinentry-qt;
}
