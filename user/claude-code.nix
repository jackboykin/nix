{pkgs, ...}: let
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
in {
  users.users.jack.packages = [pkgs.claude-code];

  castle.links.".claude/settings.json" = json.generate "settings.json" {
    model = "opus";
    theme = "dark";
    viewMode = "default";
    cleanupPeriodDays = 120;
    autoMemoryEnabled = false;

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
      command = "jq -rf ${statusLine}";
    };

    hooks.SessionStart = [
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

    enabledPlugins."ago@ago" = true;
    extraKnownMarketplaces.ago.source = {
      source = "directory";
      path = "/home/jack/Projects/ago";
    };

    enabledPlugins."quarry@quarry" = true;
    extraKnownMarketplaces.quarry.source = {
      source = "directory";
      path = "/home/jack/Projects/quarry";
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
}
