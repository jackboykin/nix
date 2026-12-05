{pkgs, ...}: let
  inherit (import ../theme.nix) colors ui;

  toml = pkgs.formats.toml {};

  tsLang = name: {
    inherit name;
    language-servers = ["tsgo"];
  };
in {
  users.users.jack.packages = [pkgs.helix];

  environment.sessionVariables = {
    EDITOR = "hx";
    VISUAL = "hx";
  };

  castle.links.".config/helix" = pkgs.linkFarm "helix-config" {
    "config.toml" = ./helix.toml;

    "languages.toml" = toml.generate "languages.toml" {
      language-server = {
        tsgo = {
          command = "tsc";
          args = ["--lsp" "--stdio"];
        };
        rust-analyzer.config = {
          check.command = "clippy";
          inlayHints = {
            bindingModeHints.enable = true;
            closureReturnTypeHints.enable = "always";
          };
        };
      };

      language = [
        (tsLang "typescript")
        (tsLang "javascript")
        (tsLang "tsx")
        {
          name = "markdown";
          soft-wrap.enable = true;
        }
      ];
    };

    "themes/bellatrix.toml" = toml.generate "bellatrix.toml" {
      "ui.background" = {bg = colors.background;};
      "ui.popup" = {
        fg = colors.foreground;
        bg = colors.surface0;
      };
      "ui.text" = colors.foreground;
      "ui.text.focus" = {
        fg = colors.foreground;
        bg = colors.surface1;
      };
      "ui.virtual.indent-guide" = colors.surface1;
      "ui.virtual.inlay-hint" = {
        fg = colors.surface2;
        modifiers = ["italic"];
      };
      "ui.selection" = {bg = ui.selection;};
      "ui.cursor.primary" = {
        fg = colors.background;
        bg = colors.magenta;
      };
      "ui.cursor.insert" = {
        fg = colors.background;
        bg = colors.green;
      };
      "ui.linenr" = colors.surface2;
      "ui.linenr.selected" = {
        fg = colors.magenta;
        modifiers = ["bold"];
      };
      "ui.statusline" = {
        fg = colors.foreground;
        bg = colors.surface0;
      };
      "ui.statusline.normal" = {
        fg = colors.background;
        bg = colors.blue;
        modifiers = ["bold"];
      };
      "ui.statusline.insert" = {
        fg = colors.background;
        bg = colors.green;
        modifiers = ["bold"];
      };
      "ui.statusline.select" = {
        fg = colors.background;
        bg = colors.magenta;
        modifiers = ["bold"];
      };
      "ui.bufferline.active" = {
        fg = colors.foreground;
        bg = colors.surface1;
        modifiers = ["bold"];
      };

      "error" = colors.red;
      "warning" = colors.yellow;
      "info" = colors.blue;
      "hint" = colors.cyan;
      "diagnostic.error" = {
        underline = {
          color = colors.red;
          style = "curl";
        };
      };

      "diff.plus" = colors.gitAdded;
      "diff.minus" = colors.gitDeleted;
      "diff.delta" = colors.gitModified;

      "type" = {
        fg = colors.yellow;
        modifiers = ["italic"];
      };
      "constant" = colors.orange;
      "string" = colors.green;
      "comment" = {
        fg = colors.surface2;
        modifiers = ["italic"];
      };
      "variable.parameter" = {
        fg = colors.red;
        modifiers = ["italic"];
      };
      "variable.other.member" = colors.cyan;
      "keyword" = colors.magenta;
      "function" = {
        fg = colors.blue;
        modifiers = ["italic"];
      };
      "namespace" = {
        fg = colors.yellow;
        modifiers = ["italic"];
      };

      "markup.heading" = {
        fg = colors.yellow;
        modifiers = ["bold"];
      };
      "markup.link.url" = {
        fg = colors.cyan;
        underline.style = "line";
      };
    };
  };
}
