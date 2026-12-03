{
  config,
  lib,
  pkgs,
  ...
}: {
  users.users.jack.packages = [pkgs.rex];

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [7297];

  programs.ssh.extraConfig = "Include ${pkgs.rex}/share/rex/ssh_config.d/50-rex.conf";

  systemd.user.services.rex = {
    description = "Rex server";
    wantedBy = ["default.target"];
    enableDefaultPath = false;
    unitConfig.ConditionUser = "jack";
    serviceConfig = {
      ExecStart = "${lib.getExe pkgs.rex} server run --extra-listen tailnet://:7297";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  systemd.user.services.rex-resume = {
    description = "Programs in Rex terminals, started again after a restart";
    wantedBy = ["default.target"];
    wants = ["rex.service"];
    after = ["rex.service"];
    path = [pkgs.rex];
    unitConfig.ConditionUser = "jack";
    serviceConfig = {
      ExecStart = "${lib.getExe pkgs.nushell} ${./rex-resume.nu}";
      ExecStop = "${lib.getExe pkgs.nushell} ${./rex-resume.nu} save";
      StateDirectory = "rex-resume";
      StateDirectoryMode = "0700";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  claude.settings.hooks.SessionStart = [
    {
      hooks = [
        {
          type = "command";
          command = "rex __internal session-start --agent claude --feature-session-naming=false > /dev/null 2>&1 || true";
          timeout = 5;
        }
      ];
    }
  ];

  nix.settings.netrc-file = config.sops.templates.rex-netrc.path;

  sops = {
    secrets.rex = {};
    templates.rex-netrc = {
      content = "machine pkgs.superlogical.com login rex password ${config.sops.placeholder.rex}\n";
      owner = "jack";
    };
  };
}
