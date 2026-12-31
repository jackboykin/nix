# What the firmware starts: the kernel, its initrd and what they are told, in one file that can
# be signed. It belongs to a view, so what a system starts with is part of what it is.
# There are two ways to start it: in the newest view, and in isco, the last that started well. Both
# are only names on the disk, so a view that brings no other kernel or initrd needs no other file
{
  package,
  packages,
}: {
  kernel, # with all its modules
  initrd,
  line, # what the kernel is told
  name, # os-release: what the system calls itself
}:
  package {
    name = "boot";
    inherit (kernel) version;
    source = ./boot;
    tools = with packages; [systemd python pefile];
    build = ''
      to=/build/out/usr/lib/boot
      mkdir -p $to /build/out/usr/bin /build/out/usr/lib/systemd/system/multi-user.target.wants /build/out/usr/lib/systemd/system/boot-complete.target.d
      cp ${kernel.kernel}/lib/modules/*/vmlinuz vmlinuz
      ukify build --profile 'ID=good
      TITLE=isco' --cmdline '${line} view=good' --output good.efi
      ukify build --linux vmlinuz --initrd ${initrd} --os-release @${name} --uname "$(basename ${kernel.kernel}/lib/modules/*)" \
        --profile 'ID=newest
      TITLE=the newest' --cmdline '${line}' --join-profile good.efi --output $to/linux.efi
      install -m755 boot-next boot-good /build/out/usr/bin/
      cp boot-good.service /build/out/usr/lib/systemd/system/
      cp login.conf /build/out/usr/lib/systemd/system/boot-complete.target.d/
      ln -s ../boot-good.service /build/out/usr/lib/systemd/system/multi-user.target.wants/
    '';
  }
