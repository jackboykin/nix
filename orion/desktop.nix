{pkgs, ...}: {
  environment = {
    systemPackages = with pkgs; [
      dconf
      desktop-file-utils
      gtk3
      hicolor-icon-theme
      libinput
      librsvg
      shared-mime-info
      upower
      zed
    ];

    sessionVariables = {
      GTK_A11Y = "none";
      NO_AT_BRIDGE = "1";
    };
  };
}
