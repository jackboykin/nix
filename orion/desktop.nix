{
  inputs,
  lib,
  pkgs,
  ...
}: let
  loaders = pkgs.gnome._gdkPixbufCacheBuilder_DO_NOT_USE {extraLoaders = [pkgs.librsvg];};
  qt = [pkgs.qt5.qtbase pkgs.qt6.qtbase];
in {
  imports = [inputs.laminix.nixosModules.default];

  system.daemons = with pkgs; [
    accountsservice
    dconf
    udisks
    upower
  ];

  services.udev.packages = [pkgs.libinput.out];
  systemd = {
    services.accounts-daemon = {
      wantedBy = ["graphical.target"];
      environment = {
        NIXOS_USERS_PURE = "true";
        XDG_DATA_DIRS = "/run/current-system/sw/share";
      };
      serviceConfig.PrivateTmp = false;
    };
    tmpfiles.settings."/var/lib/udisks2".d.mode = "0755";
  };

  environment = {
    laminix = {
      enable = true;
      plasma = "none";
    };

    systemPackages = with pkgs; [
      hicolor-icon-theme
      shared-mime-info
      zed-editor
    ];

    sessionVariables = {
      GDK_PIXBUF_MODULE_FILE = "${loaders}";
      GIO_EXTRA_MODULES = "${pkgs.dconf.lib}/lib/gio/modules";
      XCURSOR_PATH = ["$HOME/.icons" "$HOME/.local/share/icons"];
    };
    variables = {
      GTK_A11Y = "none";
      NO_AT_BRIDGE = "1";
    };
    profileRelativeSessionVariables = {
      GTK_PATH = ["/lib/gtk-3.0" "/lib/gtk-4.0"];
      QML2_IMPORT_PATH = map (base: "/${base.qtQmlPrefix}") qt;
      QT_PLUGIN_PATH = map (base: "/${base.qtPluginPrefix}") qt;
      XCURSOR_PATH = ["/share/icons" "/share/pixmaps"];
    };

    extraSetup = ''
      if [ -w $out/share/mime ]; then
        XDG_DATA_DIRS=$out/share PKGSYSTEM_ENABLE_FSYNC=0 ${pkgs.shared-mime-info}/bin/update-mime-database $out/share/mime >/dev/null
      fi
      if [ -w $out/share/applications ]; then
        ${pkgs.desktop-file-utils}/bin/update-desktop-database $out/share/applications
      fi
      for theme in $out/share/icons/*/; do
        theme=''${theme%/}
        if [ -L "$theme" ] && [ ! -e "$theme/icon-theme.cache" ]; then
          real=$(readlink -f "$theme")
          unlink "$theme"
          mkdir "$theme"
          ln -s "$real"/* "$theme"
        fi
        if [ -w "$theme" ]; then
          ${lib.getExe' pkgs.gtk3.out "gtk-update-icon-cache"} --force --ignore-theme-index "$theme"
        fi
      done
    '';

    etc = {
      libblockdev.source = "${pkgs.udisks.libblockdev}/etc/libblockdev";
      "udisks2/udisks2.conf".text = ''
        [udisks2]
        modules=*
        modules_load_preference=ondemand

        [defaults]
        encryption=luks2
      '';
      "UPower/UPower.conf".text = ''
        [UPower]
        CriticalPowerAction=HybridSleep
      '';
    };
  };
}
