{
  config,
  inputs,
  lib,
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
    graphics.package = pkgs.mesa-zink;
    stel-session = {
      enable = true;
      inherit address;
    };
  };

  systemd.services.llama-cpp.environment.LLAMA_ARG_DEVICE =
    if config.hardware.stel-session.enable
    then "none"
    else "Vulkan0";

  services.stel-vfio-lend = {
    enable = true;
    user = "jack";
    inherit address;
  };

  specialisation = {
    mesa.configuration = {
      environment.etc = {
        specialisation.text = "mesa";
        "modprobe.d/gpu.conf".text = lib.mkForce "blacklist stel\n";
      };
      hardware = {
        graphics.package = lib.mkForce pkgs.mesa-amd;
        stel-session.enable = lib.mkForce false;
      };
    };

    stel-dev.configuration = {
      environment.etc.specialisation.text = "stel-dev";
      boot.blacklistedKernelModules = ["stel"];
      hardware = {
        graphics.enable = lib.mkForce false;
        stel-session.enable = lib.mkForce false;
      };
      services.displayManager.plasma-login-manager.enable = lib.mkForce false;
    };
  };

  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (subject.user == "jack" && [
        "org.freedesktop.login1.set-reboot-to-boot-loader-entry",
        "org.freedesktop.login1.reboot",
        "org.freedesktop.login1.reboot-multiple-sessions",
      ].indexOf(action.id) >= 0) return polkit.Result.YES;
    });
  '';
}
