{
  config,
  inputs,
  lib,
  ...
}: let
  address = "0000:03:00.0";
  lend = {
    services.stel-vfio-lend = {
      enable = true;
      user = "jack";
      inherit address;
    };
  };
in {
  imports = [
    "${inputs.stel}/scripts/vfio-lend.nix"
    "${inputs.stel}/hosts/linux/session.nix"
  ];

  specialisation = {
    stel.configuration = lib.mkMerge [
      lend
      {
        environment.etc.specialisation.text = "stel";
        boot = {
          extraModulePackages = [
            (config.boot.kernelPackages.callPackage "${inputs.stel}/hosts/linux" {})
          ];
          extraModprobeConfig = "softdep amdgpu pre: stel";
        };

        hardware.stel-session = {
          enable = true;
          inherit address;
        };
      }
    ];

    stel-dev.configuration = lib.mkMerge [
      lend
      {
        environment.etc.specialisation.text = "stel-dev";
        boot.blacklistedKernelModules = ["amdgpu"];
        hardware.graphics.enable = lib.mkForce false;
        services = {
          desktopManager.plasma6.enable = lib.mkForce false;
          displayManager.plasma-login-manager.enable = lib.mkForce false;
        };
      }
    ];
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
