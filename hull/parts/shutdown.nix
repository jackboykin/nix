{
  workshop,
  pkgs,
  ...
}: let
  inherit (workshop) kit;
  program = "usr/lib/systemd/systemd-shutdown";
  root = pkgs.runCommand "shutdown-root" {} ''
    mkdir -p $out/etc
    touch $out/etc/initrd-release
    ln -s usr/lib $out/lib
    ln -s usr/lib $out/lib64
    ln -s ${program} $out/shutdown
  '';
  archive = kit.run "shutdown.cpio" kit.pack (
    ["-root" "${root}"]
    ++ map (package: "${package}") (
      workshop.whole (with workshop.packages; [systemd util-linux]) ++ [workshop.ground]
    )
    ++ ["-want" program]
  );
in {
  systemd = {
    mounts.run-initramfs.mountConfig = {
      What = "tmpfs";
      Where = "/run/initramfs";
      Type = "tmpfs";
      Options = "mode=0700";
    };
    services.shutdown-ramfs = {
      description = "Somewhere to stand while the root is unmounted";
      wantedBy = ["shutdown.target"];
      before = ["shutdown.target"];
      unitConfig = {
        DefaultDependencies = false;
        RequiresMountsFor = "/run/initramfs";
        ConditionPathExists = "!/run/initramfs/shutdown";
      };
      serviceConfig.Type = "oneshot";
      script = ''
        cd /run/initramfs
        cpio -id --quiet <${archive}
      '';
    };
  };
}
