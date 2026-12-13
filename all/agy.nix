{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (config.users.users.jack) home;
  grimoire = "${home}/core/grimoire";
  json = pkgs.formats.json {};
in {
  options.agy = {
    hooks = lib.mkOption {
      type = lib.types.attrsOf lib.types.attrs;
      default = {};
    };

    plugins = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = {};
    };
  };

  config = {
    users.users.jack.packages = [
      pkgs.agy
      (pkgs.writeShellScriptBin "agy-api" ''
        GEMINI_API_KEY=$(< ${config.sops.secrets.gemini-api.path}) exec agy --settings '{"modelProvider":"gemini"}' "$@"
      '')
    ];

    sops.secrets.gemini-api.owner = "jack";

    castle.links =
      {
        ".gemini/GEMINI.md" = "${grimoire}/rules.md";
        ".gemini/config/skills" = "${grimoire}/skills";
        ".gemini/config/hooks.json" = json.generate "agy-hooks.json" config.agy.hooks;
      }
      // lib.mapAttrs' (name: lib.nameValuePair ".gemini/config/plugins/${name}") config.agy.plugins;

    agy.hooks = {
      ago = {
        SessionStart = [
          {
            type = "command";
            command = "ago --hook agy 2>/dev/null || echo '{}'";
          }
        ];
        Stop = [
          {
            type = "command";
            command = "ago -k 2>/dev/null; echo '{\"decision\":\"allow\"}'";
          }
        ];
      };

      quarry = {
        SessionStart = [
          {
            type = "command";
            command = "quarry -h 2>&1 | jq -Rs '{injectSteps: [{systemMessage: {systemMessage: .}}]}'";
          }
        ];
      };
    };
  };
}
