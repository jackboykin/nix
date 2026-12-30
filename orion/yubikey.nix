{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (config.sops) secrets;
  pcsclite = pkgs.pcscliteWithPolkit;
in {
  users.users = {
    jack.packages = [pkgs.yubikey-manager];
    pcscd = {};
  };

  system.daemons = [pcsclite];
  services.udev.packages = [pkgs.ccid];
  systemd = {
    sockets.pcscd.wantedBy = ["sockets.target"];
    services.pcscd = {
      environment.PCSCLITE_HP_DROPDIR = "${pkgs.ccid}/pcsc/drivers";
      serviceConfig.ExecStart = ["" "${lib.getExe pcsclite} --foreground --auto-exit"];
    };
  };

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
    serviceConfig = {
      ExecStart = "${lib.getExe' pkgs.writ "writ-agent"} %t/writ-agent ${secrets.yubikey-pin.path} ${secrets.yubikey-seed.path}";
      Restart = "on-failure";
    };
  };

  environment.etc."environment.d/writ-agent.conf".text = ''
    SSH_AUTH_SOCK=''${XDG_RUNTIME_DIR}/writ-agent
  '';
  environment.extraInit = ''
    if [ -z "$SSH_AUTH_SOCK" -a -n "$XDG_RUNTIME_DIR" ]; then
      export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/writ-agent"
    fi
  '';
}
