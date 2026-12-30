{
  config,
  pkgs,
  ...
}: let
  grimoire = "${config.users.users.jack.home}/core/grimoire";
in {
  users.users.jack.packages = [pkgs.pi];

  castle.links = {
    ".pi/agent/AGENTS.md" = "${grimoire}/rules.md";
    ".pi/agent/settings.json" = "${grimoire}/pi/settings.json";
    ".pi/agent/skills" = "${grimoire}/skills";
  };
}
