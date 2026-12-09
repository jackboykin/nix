{
  lib,
  pkgs,
  ...
}: let
  rex = lib.getExe pkgs.rex;

  hooks = (pkgs.formats.json {}).generate "hooks.json" {
    hooks.SessionStart = [
      {
        hooks = [
          {
            type = "command";
            command = "${rex} __internal session-start --agent claude --feature-session-naming=false 2>/dev/null || true";
            timeout = 5;
          }
        ];
      }
    ];
  };

  plugin = pkgs.runCommand "rex-claude-plugin" {} ''
    mkdir -p $out/hooks
    cp ${hooks} $out/hooks/hooks.json
  '';
in {
  users.users.jack.packages = [pkgs.rex];

  programs.ssh.extraConfig = lib.mkBefore "Include ${pkgs.rex}/share/rex/ssh_config.d/50-rex.conf\n";

  claude.plugins.rex = plugin;
}
