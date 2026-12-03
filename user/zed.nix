{
  config,
  lib,
  pkgs,
  ...
}: let
  json = pkgs.formats.json {};

  host = ''(with builtins.getFlake "${config.environment.sessionVariables.NH_FLAKE}"; nixosConfigurations // darwinConfigurations).${config.networking.hostName}'';

  tsLang.language_servers = [
    "typescript-ls"
    "!vtsls"
    "!eslint"
    "!tailwindcss-language-server"
    "..."
  ];
in {
  environment.systemPackages = [pkgs.zed-editor];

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
        nixpkgs.expr = "${host}.pkgs";
        options.host.expr = "${host}.options";
      };
    };
  };
}
