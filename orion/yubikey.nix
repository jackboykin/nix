{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (config.sops) secrets;
in {
  users.users.jack.packages = [pkgs.yubikey-manager];

  services.pcscd.enable = true;
  sops.secrets = {
    yubikey-pin.owner = "jack";
    yubikey-seed.owner = "jack";
  };

  systemd.user.services.writ-agent = {
    description = "ssh agent for the YubiKey";
    wantedBy = ["default.target"];
    serviceConfig = {
      ExecStart = "${lib.getExe' pkgs.writ "writ-agent"} %t/writ-agent ${secrets.yubikey-pin.path} ${secrets.yubikey-seed.path}";
      Restart = "on-failure";
    };
  };

  environment.extraInit = ''
    if [ -z "$SSH_AUTH_SOCK" -a -n "$XDG_RUNTIME_DIR" ]; then
      export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/writ-agent"
    fi
  '';
}
