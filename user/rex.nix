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
    mkdir -p $out/hooks $out/skills/rex
    cp ${hooks} $out/hooks/hooks.json
    {
      printf '%s\n' --- 'name: rex' \
        'description: Use the rex CLI to manage Rex sessions, open tabs, arrange panes, run commands, inspect terminal output, and control connected Rex apps.' \
        --- ""
      ${rex} --autostart=false __internal skill --feature-session-naming=false
    } > $out/skills/rex/SKILL.md
  '';
in {
  users.users.jack.packages = [pkgs.rex];

  programs.ssh.extraConfig = lib.mkBefore "Include ${pkgs.rex}/share/rex/ssh_config.d/50-rex.conf\n";

  claude.plugins.rex = plugin;
}
