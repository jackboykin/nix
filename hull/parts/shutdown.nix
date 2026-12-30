{
  config,
  lib,
  pkgs,
  ...
}: let
  os = config.environment.etc.os-release.source;
  file = target: source: {
    inherit source target;
    dlopen = {
      usePriority = "recommended";
      features = [];
    };
  };
  contents = pkgs.writeText "shutdown-ramfs.json" (builtins.toJSON {
    contents = [
      (file "/shutdown" "${pkgs.systemd}/lib/systemd/systemd-shutdown")
      (file "/etc/initrd-release" "${os}")
      (file "/etc/os-release" "${os}")
      (file null "${pkgs.coreutils}/bin")
      (file null pkgs.runtimeShell)
    ];
  });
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
        ConditionFileIsExecutable = "!/run/initramfs/shutdown";
      };
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${lib.getExe' pkgs.makeInitrdNGTool "make-initrd-ng"} ${contents} /run/initramfs";
        ProtectSystem = "strict";
        ReadWritePaths = "/run/initramfs";
        ProtectHome = true;
        PrivateNetwork = true;
      };
    };
  };
}
