{
  config,
  inputs,
  pkgs,
  ...
}: {
  imports = [inputs.bcachefs.nixosModules.default];

  nixpkgs.hostPlatform = "x86_64-linux";

  hardware = {
    cpu.amd.updateMicrocode = true;
    firmware = [
      (pkgs.runCommand "linux-firmware-orion" {} ''
        mkdir -p $out/lib/firmware
        cp -r ${pkgs.linux-firmware}/lib/firmware/{amdgpu,rtl_nic} $out/lib/firmware
      '')
    ];
  };

  boot = {
    initrd = {
      availableKernelModules = [
        "nvme"
        "xhci_pci"
        "usbhid"
        "hid_generic"
        "usb_storage"
        "sd_mod"
      ];
      luks = {
        devices.root = {
          device = "/dev/disk/by-partuuid/35e93472-9615-448f-a971-705f868d6d58";
          allowDiscards = true;
          bypassWorkqueues = true;
          crypttabExtraOpts = [
            "tpm2-device=auto"
            "timeout=60s"
          ];
        };
        cryptoModules = [
          "aesni_intel"
          "xts"
        ];
      };
    };
    kernelParams = [
      "processor.bm_check_disable=1"
    ];
    # https://github.com/koverstreet/bcachefs-tools/issues/1237; drop once lookup returns its errors
    bcachefs.modulePackage =
      (config.boot.kernelPackages.callPackage config.boot.bcachefs.package.kernelModule {
        llvmPackages.libclang = pkgs.clang-release;
      }).overrideAttrs
      (o: {patches = (o.patches or []) ++ [../patches/bcachefs-lookup-errors.patch];});
  };

  fileSystems = {
    "/" = {
      device = "/dev/mapper/root";
      fsType = "bcachefs";
      options = ["noatime"];
    };
    "/boot" = {
      device = "/dev/disk/by-partuuid/6e01cc4f-fd98-4787-b923-b3043f12b972";
      fsType = "vfat";
      options = ["fmask=0177" "dmask=0077"];
    };
  };

  zramSwap.enable = true;
}
