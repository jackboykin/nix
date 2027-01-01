{
  config,
  lib,
  pkgs,
  ...
}: let
  json = pkgs.formats.json {};

  repo = config.environment.sessionVariables.NH_FILE;
  data =
    if pkgs.stdenv.hostPlatform.isDarwin
    then "Library/Application Support/Zed"
    else ".local/share/zed";
  extension =
    if pkgs.stdenv.hostPlatform.isDarwin
    then pkgs.nib-zed
    else "${pkgs.nib-zed}/lib/nib-zed";

  tsLang.language_servers = [
    "typescript-ls"
    "!vtsls"
    "!eslint"
    "!tailwindcss-language-server"
    "..."
  ];
in {
  castle.links = {
    "${data}/extensions/installed/nib" = extension;

    ".config/nib/context.nix" = pkgs.writeText "context.nix" ''
      _: let
        hosts = import ${repo};
      in {
        "${repo}" = hosts.orion;
        "${repo}/lepus" = hosts.lepus;
      }
    '';

    ".config/zed/settings.json" = json.generate "settings.json" {
      auto_update = false;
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
        Nix.language_servers = ["nib" "!nil" "!nixd"];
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
      };
    };
  };
}
