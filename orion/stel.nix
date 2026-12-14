{
  config,
  inputs,
  pkgs,
  ...
}: let
  address = "0000:03:00.0";
in {
  imports = [
    "${inputs.stel}/scripts/vfio-lend.nix"
    "${inputs.stel}/hosts/linux/session.nix"
  ];

  boot.extraModulePackages = [
    (config.boot.kernelPackages.callPackage "${inputs.stel}/hosts/linux" {})
  ];
  environment.etc."modprobe.d/gpu.conf".text = "blacklist amdgpu\n";

  hardware = {
    graphics = {
      enable = true;
      package = pkgs.mesa-amd;
    };
    stel-session = {
      enable = true;
      inherit address;
    };
  };

  services.stel-vfio-lend = {
    enable = true;
    user = "jack";
    inherit address;
  };
}
