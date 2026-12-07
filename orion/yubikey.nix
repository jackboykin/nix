{
  lib,
  pkgs,
  ...
}: {
  users.users.jack.packages = [pkgs.yubikey-manager];

  services.yubikey-agent.enable = true;
  programs.gnupg.agent.pinentryPackage = pkgs.pinentry-qt;
  systemd.user.services.yubikey-agent = {
    wantedBy = lib.mkForce ["graphical-session.target"];
    partOf = ["graphical-session.target"];
    after = ["graphical-session.target"];
  };
}
