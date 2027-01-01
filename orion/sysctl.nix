{
  config,
  lib,
  ...
}: let
  file = "sysctl.d/60-orion.conf";
  settings = {
    "vm.swappiness" = 100;
    "vm.watermark_boost_factor" = 0;
    "vm.watermark_scale_factor" = 125;
    "vm.page-cluster" = 0;
    "vm.dirty_bytes" = 268435456;
    "vm.dirty_background_bytes" = 67108864;
    "vm.vfs_cache_pressure" = 50;

    "vm.max_map_count" = 1048576;
    "vm.mmap_rnd_bits" = 32;

    "kernel.kptr_restrict" = 1;
    "kernel.sysrq" = 496;

    "fs.inotify.max_user_instances" = 524288;
    "fs.inotify.max_user_watches" = 524288;

    "fs.protected_fifos" = 2;
    "fs.protected_regular" = 2;

    "net.core.default_qdisc" = "fq";

    "net.ipv4.conf.all.accept_redirects" = 0;
    "net.ipv4.conf.default.accept_redirects" = 0;
    "net.ipv6.conf.default.accept_redirects" = 0;
  };
in {
  environment.etc.${file}.text = lib.concatLines (
    lib.mapAttrsToList (key: value: "${key}=${toString value}") settings
  );
  systemd.services.systemd-sysctl.restartTriggers = [config.environment.etc.${file}.source];
}
