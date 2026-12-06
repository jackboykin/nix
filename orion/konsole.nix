{pkgs, ...}: let
  theme = import ../theme.nix;

  profile = ''
    [General]
    Name=Bellatrix
    Parent=FALLBACK/
    ShowTerminalSizeHint=false
    TerminalColumns=${toString theme.terminal.columns}
    TerminalRows=${toString theme.terminal.rows}

    [Appearance]
    ColorScheme=Bellatrix
    Font=${theme.fonts.mono},${toString theme.fonts.size},-1,5,50,0,0,0,0,0
  '';

  konsolerc = ''
    MenuBar=Disabled

    [Desktop Entry]
    DefaultProfile=Bellatrix.profile

    [KonsoleWindow]
    RememberWindowSize=false
  '';
in {
  castle.links = {
    ".local/share/konsole/Bellatrix.profile" =
      pkgs.writeText "Bellatrix.profile" profile;
    ".config/konsolerc" = pkgs.writeText "konsolerc" konsolerc;
  };
}
