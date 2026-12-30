{
  inputs,
  pkgs,
  ...
}: {
  imports = [inputs.laminix.nixosModules.default];

  environment.laminix = {
    enable = true;
    pruneProfiles = true;
  };

  services.libinput.enable = true;

  programs = {
    dconf.enable = true;
    gdk-pixbuf.modulePackages = [pkgs.librsvg];
  };

  gtk.iconCache.enable = true;

  environment.systemPackages = [pkgs.zed-editor];
}
