{
  config,
  lib,
  opt,
  workshop,
  ...
}: let
  inherit (lib) types;
  inherit (config.system) build;
  cfg = config.boot;
  strings = opt (types.listOf types.str) [];
in {
  options = {
    boot = {
      linux = {
        config = lib.mkOption {type = types.path;};
        patches = opt (types.listOf types.path) [];
        modules = lib.mkOption {type = types.raw;};
      };
      line = strings;
      initrd = {
        modules = strings;
        more = opt (types.listOf types.raw) [];
        wanted = strings;
      };
    };
  };

  config = {
    boot.line = ["rw" "loglevel=4" "lsm=landlock,yama,bpf"];

    environment.etc = {
      machine-id.source = "/var/lib/machine-id";
      mtab.source = "/proc/mounts";
    };

    system = {
      packages = [build.kernel build.boot];
      build = {
        kernel = workshop.kernel cfg.linux;
        initrd = workshop.initrd (cfg.initrd // {inherit (build) kernel;});
        boot = workshop.boot {
          inherit (build) kernel initrd;
          line = toString cfg.line;
          name = config.environment.etc.os-release.source;
        };
      };
    };
  };
}
