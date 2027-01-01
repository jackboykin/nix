{
  inputs,
  pkgs,
  ...
}: {
  boot = {
    linux = {
      config = ./kernel.config;
      # lore.kernel.org/all/20261105031530.280442-1-tianyaxiong@kylinos.cn; drop once a fix is merged
      # lore.kernel.org/all/20261010005227.976-1-linux@alanderk.com; drop once upstream lets rust sit beside lto and btf
      patches = [
        ../packages/patches/linux-ftrace-module-enable.patch
        ../packages/patches/linux-rust-lto-btf.patch
      ];
      modules = all: [all.bcachefs (all.stel inputs.stel)];
    };
    line = ["SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_BURST=50" "panic=10"];
  };

  systemd = {
    conf.system.Manager = {
      RuntimeWatchdogSec = "30s";
      DefaultIOAccounting = false;
      DefaultIPAccounting = false;
      DefaultMemoryZSwapWriteback = false;
    };
    services.scx = {
      description = "Scheduler";
      wantedBy = ["multi-user.target"];
      serviceConfig = {
        ExecStart = "${pkgs.scx_cosmos}/bin/scx_cosmos";
        Restart = "always";
      };
    };
  };
}
