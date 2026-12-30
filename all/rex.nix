{
  lib,
  pkgs,
  ...
}: let
  hooks = (pkgs.formats.json {}).generate "hooks.json" {
    hooks.SessionStart = [
      {
        hooks = [
          {
            type = "command";
            command = ''
              [ -z "$REX_BLOCK" ] || {
                ${lib.getExe pkgs.rex} __internal session-start --agent claude --feature-session-naming=false > /dev/null 2>&1
                echo "You're in Rex, and \$REX_BLOCK is your pane. The guide is /rex."
              }
            '';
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
