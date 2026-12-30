{
  config,
  inference,
  pkgs,
  ...
}: let
  models = pkgs.writeText "models.json" (builtins.toJSON {
    providers.local = {
      baseUrl = "http://127.0.0.1:${toString inference.port}";
      api = "anthropic-messages";
      apiKey = "local";
      compat = {
        forceAdaptiveThinking = true;
        allowEmptySignature = true;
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
  castle.links.".pi/agent/models.json" = models;
}
