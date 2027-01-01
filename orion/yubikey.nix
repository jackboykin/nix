{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (config.sops) secrets;
in {
  users.users = {
    jack.packages = [pkgs.yubikey-manager];
    pcscd = {};
  };

  environment = {
    systemPackages = [pkgs.ccid pkgs.pcsclite];
    sessionVariables.SSH_AUTH_SOCK = "/run/user/${toString config.users.users.jack.uid}/writ-agent";
  };
  systemd.sockets.pcscd.wantedBy = ["sockets.target"];

  security.polkit = ''
    polkit.addRule(function(action, subject) {
      if (subject.user == "jack" && action.id.indexOf("org.debian.pcsc-lite.") == 0) return polkit.Result.YES;
    });
  '';
  sops.secrets = {
    yubikey-pin.owner = "jack";
    yubikey-seed.owner = "jack";
  };

  systemd.user.services.writ-agent = {
    description = "ssh agent for the YubiKey";
    wantedBy = ["default.target"];
    unitConfig.ConditionUser = "jack";
    serviceConfig = {
      ExecStart = "${lib.getExe' pkgs.writ "writ-agent"} %t/writ-agent ${secrets.yubikey-pin.path} ${secrets.yubikey-seed.path}";
      Restart = "on-failure";
    };
  };
}
