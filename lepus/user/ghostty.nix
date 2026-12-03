{
  lib,
  pkgs,
  ...
}: let
  theme = import ../../theme.nix;
  inherit (theme) colors ui;

  settings =
    [
      ["auto-update" "off"]
      ["font-feature" "-calt"]
      ["font-feature" "-liga"]
      ["font-feature" "-dlig"]
      ["window-width" "143"]
      ["window-height" "41"]
      ["macos-option-as-alt" "left"]

      ["background" colors.background]
      ["foreground" colors.foreground]
      ["cursor-color" colors.magenta]
      ["cursor-text" colors.background]
      ["selection-background" ui.selection]
      ["selection-foreground" colors.foreground]
    ]
    ++ lib.imap0 (i: color: ["palette" "${toString i}=${color}"]) theme.ansi;
in {
  environment.systemPackages = [pkgs.ghostty];

  castle.links."Library/Application Support/com.mitchellh.ghostty/config.ghostty" =
    pkgs.writeText "config.ghostty"
    (lib.concatMapStrings (s: "${builtins.elemAt s 0} = ${builtins.elemAt s 1}\n") settings);
}
