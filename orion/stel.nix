{
  config,
  inputs,
  lib,
  opt,
  pkgs,
  ...
}: {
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

    systemd.tmpfiles.settings."/run/opengl-driver"."L+".argument = "${pkgs.buildEnv {
      name = "graphics-drivers";
      paths = [pkgs.mesa-amd] ++ config.hardware.graphics.extraPackages;
    }}";
  };
}
