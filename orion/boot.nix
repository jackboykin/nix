{
  inputs,
  lib,
  pkgs,
  ...
}: {
  imports = [inputs.lanzaboote.nixosModules.lanzaboote];

  boot = {
    kernelPackages = pkgs.linuxPackagesFor pkgs.linux-orion;
    kernelParams = [
      "SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_BURST=50"
      "panic=10"
    ];

    loader = {
      timeout = 0;
      # stel flips only to surfaces of the size the firmware left; drop once stel sets the scaler
      systemd-boot.consoleMode = "max";
      efi.canTouchEfiVariables = true;
    };
    lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
    };

    initrd = {
      includeDefaultModules = false;
      allowMissingModules = true;
    };
    tmp.cleanOnBoot = true;
    kexec.enable = false;
  };

  system = {
    nixos-init.enable = true;
    etc.overlay.enable = true;
  };

  systemd = {
    settings.Manager.RuntimeWatchdogSec = "30s";
    tpm2.enable = false;
    services.scx = {
      wantedBy = ["multi-user.target"];
      serviceConfig.ExecStart = lib.getExe' pkgs.scx.rustscheds "scx_cosmos";
    };
  };
}
