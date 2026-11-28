{
  config,
  pkgs,
  ...
}: {
  nixpkgs.hostPlatform = "x86_64-linux";

  hardware = {
    cpu.amd.updateMicrocode = true;
    graphics.package = pkgs.mesa-orion;
    firmware = [
      (pkgs.runCommand "linux-firmware-orion" {} ''
        mkdir -p $out/lib/firmware
        cp -r ${pkgs.linux-firmware}/lib/firmware/{amdgpu,rtl_nic} $out/lib/firmware
      '')
    ];
  };

  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNELS=="0000:03:00.0", ENV{ID_SEAT}="none", MODE="0600"
  '';

  boot = {
    extraModulePackages = [
      (config.boot.kernelPackages.callPackage "${pkgs.stel-src}/hosts/linux" {})
    ];
    extraModprobeConfig = "softdep amdgpu pre: stel";
    initrd.availableKernelModules = [
      "nvme"
      "xhci_pci"
      "usbhid"
      "hid_generic"
      "usb_storage"
      "sd_mod"
    ];
    kernelParams = [
      "processor.bm_check_disable=1"
    ];
  };

  fileSystems = {
    "/" = {
      device = "/dev/disk/by-uuid/d7dab88b-0bcc-4878-8e42-5c62114864e1";
      fsType = "ext4";
      options = ["noatime"];
    };
    "/boot" = {
      device = "/dev/disk/by-uuid/F5E5-BFBC";
      fsType = "vfat";
      options = ["fmask=0177" "dmask=0077"];
    };
  };

  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 16 * 1024;
    }
  ];
}
