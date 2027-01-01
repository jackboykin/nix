{
  lib,
  pkgs,
  ...
}: let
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
      <cachedir>/usr/lib/fontconfig/cache</cachedir>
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
    systemPackages = with pkgs; [fontconfig fontconfig-tools fonts];
    etc.fonts.source = pkgs.runCommand "fonts-conf" {nativeBuildInputs = [pkgs.fontconfig];} ''
      mkdir -p $out/conf.d
      ln -s /usr/share/fontconfig/etc/fonts.conf $out/
      ln -s ${conf} $out/conf.d/52-orion.conf
      for conf in /usr/share/fontconfig/etc/conf.d/*.conf; do
        name=$(basename "$conf")
        [ "$name" != 10-sub-pixel-none.conf ] || name=10-sub-pixel-rgb.conf
        ln -s "/usr/share/fontconfig/conf.avail/$name" $out/conf.d/
      done
    '';
  };
}
