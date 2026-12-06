{
  lib,
  pkgs,
  ...
}: let
  theme = import ../theme.nix;
  inherit (theme) colors fonts terminal;
  ansi = builtins.elemAt theme.ansi;
  toRGB = hex: lib.concatStringsSep "," (theme.rgb hex);

  colorscheme =
    ''
      [General]
      Description=Bellatrix
      Opacity=1
      Wallpaper=

      [Background]
      Color=${toRGB colors.background}

      [BackgroundIntense]
      Color=${toRGB colors.background}

      [Foreground]
      Color=${toRGB colors.foreground}

      [ForegroundIntense]
      Color=${toRGB (ansi 15)}
    ''
    + lib.concatMapStrings (i: ''
      [Color${toString i}]
      Color=${toRGB (ansi i)}

      [Color${toString i}Intense]
      Color=${toRGB (ansi (i + 8))}

    '') (lib.range 0 7);

  kwiterminalrc = ''
    [Appearance]
    AutoHideTabBar=true
    ColorScheme=konsole:Bellatrix.colorscheme
    FontFamily=${fonts.mono}
    FontPointSize=${toString fonts.size}
    UseSystemFont=false

    [Behavior]
    UseCustomWindowSize=true
    WindowColumns=${toString terminal.columns}
    WindowRows=${toString terminal.rows}
  '';
in {
  users.users.jack.packages = [pkgs.kwi];

  castle.links = {
    ".local/share/konsole/Bellatrix.colorscheme" =
      pkgs.writeText "Bellatrix.colorscheme" colorscheme;
    ".config/kwiterminalrc" = pkgs.writeText "kwiterminalrc" kwiterminalrc;
  };
}
