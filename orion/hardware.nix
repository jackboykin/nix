{pkgs, ...}: let
  disk = "fa75660f-bcef-4e84-8910-cbc381039735";
in {
  environment.systemPackages = with pkgs; [bcachefs device-mapper dosfstools linux-firmware zram-generator];

  boot = {
    line = [
      "root=/dev/mapper/root"
      "rootfstype=bcachefs"
      "rootflags=noatime"
      "rd.luks.name=${disk}=root"
      "rd.luks.options=tpm2-device=auto,timeout=60s,discard,no-read-workqueue,no-write-workqueue"
      "processor.bm_check_disable=1"
    ];
    initrd.modules = ["nvme" "sd_mod" "usb_storage" "usbhid" "hid_generic" "xhci_pci"];
  };

  systemd = {
    services."systemd-zram-setup@" = {
      restartIfChanged = false;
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
  environment.etc = {
    fstab.text = "/dev/disk/by-partuuid/6e01cc4f-fd98-4787-b923-b3043f12b972 /boot vfat fmask=0177,dmask=0077 0 0\n";
    "systemd/zram-generator.conf".text = ''
      [zram0]
      compression-algorithm=zstd
      zram-size=ram / 2
    '';
  };
}
