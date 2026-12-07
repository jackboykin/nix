{
  inputs,
  lib,
  pkgs,
  ...
}: {
  imports = [inputs.laminix.nixosModules.default];

  services = {
    displayManager.plasma-login-manager.enable = true;
    desktopManager.plasma6.enable = true;
    power-profiles-daemon.enable = false;
    fwupd.enable = false;
    geoclue2.enable = false;
    orca.enable = false;
    speechd.package = pkgs.speechd.override {
      espeak = pkgs.espeak.override {mbrolaSupport = false;};
    };
  };

  environment = {
    plasma6.excludePackages = with pkgs.kdePackages; [
      elisa
      khelpcenter
      plasma-browser-integration
    ];
    laminix = {
      enable = true;
      pruneProfiles = true;
    };
  };

  nixpkgs.overlays = [
    (final: prev: {
      kdePackages = prev.kdePackages.overrideScope (_: _: {
        drkonqi = final.emptyDirectory;
        phonon-vlc = final.emptyDirectory;
      });
    })
  ];

  castle.links.".config/baloofilerc" = pkgs.writeText "baloofilerc" ''
    [Basic Settings]
    Indexing-Enabled=false
  '';

  programs = {
    kde-pim.enable = false;
    xwayland.enable = lib.mkForce false;
  };

  systemd = {
    services."drkonqi-coredump-processor@".wantedBy = lib.mkForce [];
    user.services = {
      plasma-kwin_wayland = {
        overrideStrategy = "asDropin";
        enableDefaultPath = false;
        serviceConfig.ExecStart = ["" (lib.getExe' pkgs.kdePackages.kwin "kwin_wayland_wrapper")];
      };
      plasma-gmenudbusmenuproxy.enable = false;
      plasma-kaccess.enable = false;
      plasma-xembedsniproxy.enable = false;
    };
  };

  gtk.iconCache.enable = true;
}
