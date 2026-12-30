{
  lib,
  pkgs,
  ...
}: let
  pick = name: package: files:
    pkgs.runCommand name {} ''
      install -Dm444 ${package}/share/fonts/truetype/${files}.ttf -t $out/share/fonts/truetype
    '';
  fonts = with pkgs; [
    (pick "jetbrains-mono-nl" nerd-fonts.jetbrains-mono "NerdFonts/JetBrainsMono/JetBrainsMonoNLNerdFont{,Mono}-*")
    (pick "julia-mono" julia-mono "JuliaMono-{Regular,Bold}")
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    liberation_ttf
    inter
    source-serif
  ];

  prefer = {
    sans-serif = ["Inter" "Noto Sans"];
    serif = ["Source Serif 4" "Noto Serif" "Liberation Serif"];
    monospace = ["JetBrainsMonoNL Nerd Font" "JuliaMono" "Noto Sans Mono"];
    emoji = ["Noto Color Emoji" "Noto Sans Symbols 2"];
  };
  family = name: "<family>${name}</family>";
  alias = generic: names: ''
    <alias binding="same">${family generic}<prefer>${lib.concatMapStrings family names}</prefer></alias>
  '';

  conf = pkgs.writeText "52-orion.conf" ''
    <?xml version='1.0'?>
    <!DOCTYPE fontconfig SYSTEM 'urn:fontconfig:fonts.dtd'>
    <fontconfig>
      ${lib.concatMapStrings (font: "<dir>${font}</dir>") fonts}
      <cachedir>${pkgs.makeFontsCache {fontDirectories = fonts;}}</cachedir>
      ${lib.concatStrings (lib.mapAttrsToList alias prefer)}
      <selectfont>
        <rejectfont><pattern><patelt name="scalable"><bool>false</bool></patelt></pattern></rejectfont>
        <rejectfont><pattern><patelt name="fontformat"><string>Type 1</string></patelt></pattern></rejectfont>
      </selectfont>
      <match target="font"><edit name="embeddedbitmap" mode="assign"><bool>false</bool></edit></match>
    </fontconfig>
  '';
in {
  environment = {
    systemPackages = [pkgs.fontconfig];
    etc.fonts.source = pkgs.runCommand "fonts-conf" {} ''
      mkdir -p $out/conf.d
      ln -s ${pkgs.fontconfig.out}/etc/fonts/fonts.conf $out
      for conf in ${pkgs.fontconfig.out}/etc/fonts/conf.d/*.conf; do
        case $conf in
          *sub-pixel-none*) ln -s ${pkgs.fontconfig.out}/share/fontconfig/conf.avail/10-sub-pixel-rgb.conf $out/conf.d ;;
          *) ln -s "$conf" $out/conf.d ;;
        esac
      done
      ln -s ${conf} $out/conf.d/52-orion.conf
    '';
  };
}
