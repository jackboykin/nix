{
  environment.etc."fonts/fonts.conf".text = ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
    <fontconfig>
      <dir>/System/Library/Fonts</dir>
      <dir>/Library/Fonts</dir>
      <dir>~/Library/Fonts</dir>
      <cachedir prefix="xdg">fontconfig</cachedir>
      <alias><family>sans-serif</family><prefer><family>Helvetica</family></prefer></alias>
      <alias><family>monospace</family><prefer><family>Menlo</family></prefer></alias>
    </fontconfig>
  '';
}
