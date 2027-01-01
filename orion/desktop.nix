{pkgs, ...}: {
  systemd.services.accounts-daemon.serviceConfig.ReadOnlyPaths = "";

  environment = {
    systemPackages = with pkgs; [
      accountsservice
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
