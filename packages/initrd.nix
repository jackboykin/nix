# What the kernel starts with: a view of its own, with the files in it, and nothing but what
# finds the disk, unlocks it, lays out the system's view and hands over. It knows no machine:
# the kernel's command line says which disk (rd.luks.name=, root=) and which view (view=)
{
  kit,
  package,
  packages,
  whole,
  roomWith,
  base,
  ground,
}: let
  inherit (builtins) concatStringsSep;
  units = map (u: "usr/lib/systemd/system/${u}");
in
  {
    kernel, # with all its modules
    modules ? [], # what the machine has between it and its disk and keyboard
    more ? [], # packages
    wanted ? [], # and what of them
    microcode ? true,
  }: let
    drivers = package {
      name = "initrd-modules";
      inherit (kernel) version;
      tools = [kernel] ++ (with packages; [kmod coreutils zstd]);
      build = ''
        v=$(ls /usr/lib/modules)
        to=/build/out/usr/lib/modules/$v
        mkdir -p $to
        for m in dm_mod dm_crypt aes xts sha256 bcachefs erofs overlay autofs4 efivarfs ${concatStringsSep " " modules}; do
          modprobe -S $v --show-depends $m >>needed
        done
        sed -n 's/^insmod \([^ ]*\).*/\1/p' needed | sort -u | while read -r f; do
          n=''${f##*/}
          zstd -dqc $f >$to/''${n%.zst} # they are smaller together than each alone
        done
        cp /usr/lib/modules/$v/modules.builtin* /usr/lib/modules/$v/modules.order $to/
        chmod u+w $to/*
        rm -f $to/modules.builtin*.bin
        depmod -b /build/out/usr $v
        grep -q : $to/modules.dep
      '';
    };
    way = kit.tree "way" [(kit.named "lib/view/lay" kit.lay)];
    archive = kit.run "initrd.cpio" kit.pack (["-root" "${./initrd}"]
      ++ whole (with packages; [systemd util-linux device-mapper tpm2-tss] ++ more)
      ++ [ground drivers way]
      ++ ["-want" "usr/lib/modules" "usr/lib/systemd/systemd" "usr/lib/systemd/systemd-executor" "usr/lib/systemd/systemd-shutdown" "usr/bin/mount" "usr/bin/umount" "usr/bin/systemd-cryptsetup"]
      ++ units [
        "initrd.target" "initrd-fs.target" "initrd-usr-fs.target" "initrd-root-device.target" "initrd-root-fs.target" "initrd-switch-root.target"
        "initrd-cleanup.service" "initrd-parse-etc.service" "initrd-switch-root.service" "initrd-udevadm-cleanup-db.service"
        "basic.target" "sysinit.target" "local-fs.target" "local-fs-pre.target" "swap.target" "paths.target" "slices.target" "sockets.target" "timers.target"
        "shutdown.target" "umount.target" "final.target" "reboot.target" "poweroff.target" "systemd-reboot.service" "systemd-poweroff.service"
        "cryptsetup.target" "cryptsetup-pre.target" "tpm2.target" "systemd-tpm2-setup-early.service" "systemd-pcrextend.socket" "systemd-pcrextend@.service" "systemd-pcrphase-initrd.service"
        "systemd-journald.service" "systemd-journald.socket" "systemd-journald-dev-log.socket" "systemd-modules-load.service" "modprobe@.service"
        "kmod-static-nodes.service" "systemd-tmpfiles-setup-dev-early.service" "systemd-tmpfiles-setup-dev.service"
        "systemd-udevd.service" "systemd-udevd-control.socket" "systemd-udevd-kernel.socket" "systemd-udev-trigger.service"
        "system-systemd\\x2dcryptsetup.slice" "systemd-ask-password-console.path" "systemd-ask-password-console.service"
      ]
      ++ map (g: "usr/lib/systemd/system-generators/systemd-${g}-generator") ["cryptsetup" "fstab" "tpm2"]
      ++ map (r: "usr/lib/udev/rules.d/${r}.rules") ["50-udev-default" "60-block" "60-persistent-storage" "60-tpm2-id" "80-drivers" "99-systemd" "10-dm" "13-dm-disk" "95-dm-notify"]
      # what they only load once they need it, and so do not say loudly
      ++ map (l: "usr/lib/${l}") ["cryptsetup/libcryptsetup-token-systemd-tpm2.so" "libblkid.so.1" "libcrypto.so.3" "libcryptsetup.so.12" "libkmod.so.2" "libmount.so.1" "libtss2-esys.so.0" "libtss2-mu.so.0" "libtss2-rc.so.0" "libtss2-tcti-device.so.0"]
      ++ wanted);
  in
    roomWith (whole [packages.zstd] ++ base) "initrd" ["/usr/bin/sh" "-euc" "/usr/bin/zstd -19 -T8 -qc ${archive} >made; /usr/bin/cat ${if microcode then "${packages.microcode}/lib/firmware/amd-ucode.img" else ""} made >$0" kit.out]
