{
  config,
  lib,
  pkgs,
  ...
}: let
  json = pkgs.formats.json {};

  statusLine = pkgs.writeText "statusline.jq" ''
    def k: if . >= 1000 then "\(. / 1000 | round)k" else tostring end;

    [
      (.context_window.current_usage // empty
        | ((.input_tokens // 0) + (.cache_creation_input_tokens // 0)) as $new
        | "\($new + (.cache_read_input_tokens // 0) | k) ctx", "\($new | k) new"),
      (.rate_limits // empty
        | "\(.five_hour.used_percentage // 0 | round)–\(.seven_day.used_percentage // 0 | round)% usage")
    ]
    | join(" · ")
  '';

  marketplace = pkgs.runCommand "claude-plugins" {} ''
    mkdir -p $out/.claude-plugin
    cp ${json.generate "marketplace.json" {
      name = "nix";
      owner.name = "jack";
      plugins = map (name: {
        inherit name;
        source = "./${name}";
      }) (lib.attrNames config.claude.plugins);
    }} $out/.claude-plugin/marketplace.json
    ${lib.concatLines (lib.mapAttrsToList (name: src: "cp -r ${src} $out/${name}") config.claude.plugins)}
  '';
in {
  options.claude = {
    settings = lib.mkOption {
      inherit (json) type;
    };

    plugins = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = {};
    };
  };

  config = {
    users.users.jack.packages = [pkgs.claude-code];

    castle.links.".claude/settings.json" = json.generate "settings.json" config.claude.settings;

    claude.plugins = {
      ago = "${pkgs.ago-src}/plugin";
      quarry = "${pkgs.quarry-src}/plugin";
    };

    claude.settings = {
      model = "opus";
      theme = "dark";
      viewMode = "default";
      cleanupPeriodDays = 120;

      permissions.defaultMode = "bypassPermissions";
      skipDangerousModePermissionPrompt = true;
      skipAutoPermissionPrompt = true;

      includeGitInstructions = false;
      attribution = {
        commit = "";
        pr = "";
        sessionUrl = false;
      };

      disableBundledSkills = true;
      disableWorkflows = true;
      syncClaudeAiSkills = false;
      enableArtifact = false;
      idleCompaction = false;
      switchModelsOnFlag = false;
      promptSuggestionEnabled = false;
      awaySummaryEnabled = false;
      remoteControlAtStartup = false;
      agentPushNotifEnabled = true;

      spellcheck = {
        enabled = true;
        checker = "aspell";
      };

      statusLine = {
        type = "command";
        command = "${lib.getExe pkgs.jq} -rf ${statusLine}";
      };

      enabledPlugins = lib.mapAttrs' (name: _: lib.nameValuePair "${name}@nix" true) config.claude.plugins;
      extraKnownMarketplaces.nix.source = {
        source = "directory";
        path = "${marketplace}";
      };

      env = {
        CLAUDE_CODE_DISABLE_CRON = "1";
        CLAUDE_CODE_DISABLE_EXPLORE_PLAN_AGENTS = "1";
        CLAUDE_CODE_DISABLE_TERMINAL_TITLE = "1";
        CLAUDE_CODE_NONBLOCKING_STDOUT = "1";
        CLAUDE_CODE_SCROLL_SPEED = "3";
        CLAUDE_CODE_SILENT_TURN_REMINDER = "0";
        CLAUDE_CODE_SIMPLE_SYSTEM_PROMPT = "1";
        CLAUDE_CODE_SUPPRESS_SESSION_ATTRIBUTION = "1";
        CLAUDE_CODE_TODO_REMINDER_MODE = "off";
        CLAUDE_CODE_TOTAL_TOKENS_REMINDER = "off";
      };
    };
  };
}
