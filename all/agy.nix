{
  config,
  lib,
  pkgs,
  ...
}: let
  grimoire = "${config.users.users.jack.home}/core/grimoire";

  inject = command: {
    SessionStart = [
      {
        type = "command";
        command = "${command} | jq -Rs '{injectSteps: [{systemMessage: {systemMessage: .}}]}'";
      }
    ];
  };
  hooks = lib.mapAttrs (_: inject) {
    memo = "memo 2>/dev/null";
    quarry = "quarry -h 2>&1";
  };
in {
  users.users.jack.packages = [
    pkgs.agy
    (pkgs.writeShellScriptBin "agy-api" ''
      GEMINI_API_KEY=$(< ${config.sops.secrets.gemini-api.path}) exec agy --settings '{"modelProvider":"gemini"}' "$@"
    '')
  ];

  sops.secrets.gemini-api.owner = "jack";

  castle.links = {
    ".gemini/GEMINI.md" = "${grimoire}/rules.md";
    ".gemini/config/skills" = "${grimoire}/skills";
    ".gemini/config/hooks.json" = (pkgs.formats.json {}).generate "agy-hooks.json" hooks;
  };
}
