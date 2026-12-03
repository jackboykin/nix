{
  config,
  lib,
  pkgs,
  ...
}: let
  json = pkgs.formats.json {};

  explanation = "Zed is managed by Nix.";

  flake = ''(builtins.getFlake "${config.environment.variables.NH_FLAKE}")'';

  tsLang.language_servers = [
    "typescript-ls"
    "!vtsls"
    "!eslint"
    "!tailwindcss-language-server"
    "..."
  ];
in {
  environment.systemPackages = [pkgs.zed-editor];

  launchd.user = {
    envVariables.ZED_UPDATE_EXPLANATION = explanation;

    agents.zed-update-explanation.serviceConfig = {
      ProgramArguments = ["/bin/launchctl" "setenv" "ZED_UPDATE_EXPLANATION" explanation];
      RunAtLoad = true;
    };
  };

  castle.links.".config/zed/settings.json" = json.generate "settings.json" {
    buffer_font_size = 13;
    diff_view_style = "unified";
    project_panel.dock = "left";
    session.trust_all_worktrees = true;

    theme = {
      mode = "system";
      light = "Ayu Light";
      dark = "Ayu Dark";
    };

    auto_install_extensions = lib.genAttrs [
      "nix"
      "nu"
      "tombi"
      "toml"
      "tsgo"
      "zig"
    ] (_: true);

    languages = {
      JSON.language_servers = ["..." "!package-version-server"];
      Nix.language_servers = ["nixd" "!nil"];
      TOML.language_servers = ["tombi" "!taplo" "..."];
      TypeScript = tsLang;
      TSX = tsLang;
      JavaScript = tsLang;
    };

    lsp = {
      typescript-ls.binary = {
        path = lib.getExe' pkgs.typescript "tsc";
        arguments = ["--lsp" "--stdio"];
      };
      nixd.settings = {
        nixpkgs.expr = "import ${flake}.inputs.nixpkgs { }";
        options.nix-darwin.expr = "${flake}.darwinConfigurations.lepus.options";
      };
    };
  };
}
