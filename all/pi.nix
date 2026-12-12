{
  config,
  inference,
  pkgs,
  ...
}: let
  grimoire = "${config.users.users.jack.home}/core/grimoire";
  models = pkgs.writeText "models.json" (builtins.toJSON {
    providers.local = {
      baseUrl = "http://127.0.0.1:${toString inference.port}/v1";
      api = "openai-completions";
      apiKey = "local";
      compat = {
        supportsReasoningEffort = true;
        thinkingFormat = "openai";
      };
      models = [
        {
          id = inference.name;
          reasoning = true;
          contextWindow = config.inference.context;
          maxTokens = config.inference.context;
          thinkingLevelMap = {
            off = "off";
            minimal = null;
            low = "low";
            medium = null;
            high = "high";
            xhigh = "xhigh";
          };
        }
      ];
    };
  });
in {
  users.users.jack.packages = [pkgs.pi];

  castle.links = {
    ".pi/agent/AGENTS.md" = "${grimoire}/rules.md";
    ".pi/agent/models.json" = models;
    ".pi/agent/settings.json" = "${grimoire}/pi/settings.json";
    ".pi/agent/skills" = "${grimoire}/skills";
  };
}
