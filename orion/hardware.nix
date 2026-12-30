{
  config,
  inputs,
  pkgs,
  ...
}: let
  inherit ((pkgs.extend inputs.bcachefs.overlays.default).bcachefsPackages) bcachefs-tools;
  # https://github.com/koverstreet/bcachefs-tools/issues/1237; drop once lookup returns its errors
  module =
    (config.boot.kernelPackages.callPackage bcachefs-tools.kernelModule {
      llvmPackages.libclang = pkgs.clang-release;
    }).overrideAttrs
    (o: {patches = (o.patches or []) ++ [../patches/bcachefs-lookup-errors.patch];});
in {
  hardware.firmware = [
    (pkgs.runCommand "linux-firmware-orion" {} ''
      mkdir -p $out/lib/firmware
      cp -r ${pkgs.linux-firmware}/lib/firmware/{amdgpu,rtl_nic} $out/lib/firmware
    '')
  ];

  boot = {
    extraModulePackages = [module];
    kernelModules = ["atkbd" "loop"];
    kernelParams = ["processor.bm_check_disable=1"];
    initrd = {
      availableKernelModules = [
        "aes"
        "bcachefs"
        "hid_generic"
        "nvme"
        "sd_mod"
        "sha256"
        "usb_storage"
        "usbhid"
        "xhci_pci"
      ];
      bin = [bcachefs-tools];
      store = ["${bcachefs-tools}/sbin/bcachefs"];
      packages = [bcachefs-tools];
      prepend = ["${pkgs.microcode-amd}/amd-ucode.img"];
      luks.root = {
        device = "/dev/disk/by-partuuid/35e93472-9615-448f-a971-705f868d6d58";
        options = [
          "tpm2-device=auto"
          "timeout=60s"
          "discard"
          "no-read-workqueue"
          "no-write-workqueue"
        ];
      };
    };
  };

  system = {
    daemons = [bcachefs-tools];
    fsPackages = [bcachefs-tools pkgs.dosfstools];
  };

  fileSystems = {
    "/" = {
      device = "/dev/mapper/root";
      fsType = "bcachefs";
      options = ["x-initrd.mount" "noatime"];
    };
    "/boot" = {
      device = "/dev/disk/by-partuuid/6e01cc4f-fd98-4787-b923-b3043f12b972";
      fsType = "vfat";
      options = ["fmask=0177" "dmask=0077"];
    };
  };

  systemd = {
    packages = [pkgs.zram-generator];
    services."systemd-zram-setup@" = {
      restartIfChanged = false;
      path = [pkgs.util-linux];
    };
    timers.fstrim = {
      wantedBy = ["timers.target"];
      timerConfig.OnCalendar = "weekly";
    };
    services.fstrim = {
      description = "Tell the disk what is free";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.util-linux}/bin/fstrim --all --verbose --quiet-unsupported";
      };
    };
  };
  environment.etc."systemd/zram-generator.conf".text = ''
    [zram0]
    compression-algorithm=zstd
    zram-size=ram / 2
  '';
}
