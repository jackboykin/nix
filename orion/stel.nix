{
  config,
  inputs,
  lib,
  opt,
  pkgs,
  ...
}: let
  driver = "/run/opengl-driver/lib/libstel_drm.so";
in {
  imports = ["${inputs.stel}/hosts/linux/session.nix"];

  options.hardware.graphics.extraPackages = opt (lib.types.listOf lib.types.package) [];

  config = {
    boot.extraModulePackages = [
      (config.boot.kernelPackages.callPackage "${inputs.stel}/hosts/linux" {})
    ];
    environment.etc."modprobe.d/gpu.conf".text = "blacklist amdgpu\noptions stel host_mib=17408\n";

    hardware.stel-session = {
      enable = true;
      address = "0000:03:00.0";
    };

    systemd.user.services.plasma-kwin_wayland.environment = {
      GBM_BACKENDS_PATH = "${pkgs.linkFarm "stel-gbm" {"stel_gbm.so" = driver;}}";
      __EGL_VENDOR_LIBRARY_FILENAMES = "${pkgs.writeText "stel-egl.json" (builtins.toJSON {
        file_format_version = "1.0.0";
        ICD.library_path = driver;
      })}";
    };

    systemd.tmpfiles.settings."/run/opengl-driver"."L+".argument = "${pkgs.buildEnv {
      name = "graphics-drivers";
      paths = [pkgs.mesa-amd] ++ config.hardware.graphics.extraPackages;
    }}";
  };
}
