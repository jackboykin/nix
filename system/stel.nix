{
  config,
  pkgs,
  ...
}: let
  address = "0000:03:00.0";
in {
  specialisation.stel.configuration = {
    environment.etc.specialisation.text = "stel";

    boot = {
      extraModulePackages = [
        (config.boot.kernelPackages.callPackage "${pkgs.stel-src}/hosts/linux" {})
      ];
      extraModprobeConfig = "softdep amdgpu pre: stel";
    };

    hardware.stel-session = {
      enable = true;
      inherit address;
    };

    services.stel-vfio-lend = {
      enable = true;
      user = "jack";
      inherit address;
    };
  };
}
