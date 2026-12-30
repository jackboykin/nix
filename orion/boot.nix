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
      "boot.panic_on_fail"
      "panic=10"
    ];

    loader = {
      timeout = 0;
      # stel flips only to surfaces of the size the firmware left; drop once stel sets the scaler
      systemd-boot.consoleMode = "max";
    };
    lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
      bootCounting.initialTries = 3;
    };

    initrd = {
      includeDefaultModules = false;
      allowMissingModules = true;
    };
  };

  system = {
    nixos-init.enable = true;
    etc.overlay = {
      enable = true;
      mutable = false;
    };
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
