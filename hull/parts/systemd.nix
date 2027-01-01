{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  units = import ../units.nix {inherit lib opt pkgs;};
  cfg = config.systemd;
  conf = opt (types.attrsOf (types.attrsOf (types.attrsOf types.raw))) {};

  started = lib.filterAttrs (_: unit: unit.enable && unit.startAt != "");
  sections = attrs: lib.concatStrings (lib.mapAttrsToList units.section attrs);

  rule = path: type: rule:
    lib.concatMapStringsSep " " builtins.toJSON [type path]
    + " ${rule.mode} ${rule.user} ${rule.group} ${rule.age} ${rule.argument}";
  rules = lib.concatLists (
    lib.mapAttrsToList (path: lib.mapAttrsToList (rule path)) cfg.tmpfiles.settings
  );
in {
  options = {
    systemd =
      units.options
      // {
        inherit conf;
        user = units.options;
        tmpfiles = {
          settings = opt (types.attrsOf (types.attrsOf (types.submodule {
            options = lib.genAttrs ["mode" "user" "group" "age" "argument"] (_: opt types.str "-");
          }))) {};
        };
      };
  };

  config = {
    systemd = {
      timers = units.timers (started cfg.services);

      services = {
        "user@".restartIfChanged = false;
        "user-runtime-dir@".restartIfChanged = false;
        systemd-coredump-register.forEveryone = true;
        systemd-user-sessions.restartIfChanged = false;
        systemd-logind.reloadIfChanged = true;
        systemd-journald = {
          restartTriggers = [config.environment.etc."systemd/journald.conf".source];
        };
        systemd-udevd = {
          restartTriggers = [config.environment.usr."lib/udev/rules.d/99-local.rules"];
        };

        "systemd-pcrlogin@".enable = false;
        systemd-pcrproduct.enable = false;
        systemd-sysusers.enable = false;
        systemd-coredumpd.wantedBy = ["sysinit.target"];
        systemd-oomd.wantedBy = ["multi-user.target"];
        systemd-pstore.wantedBy = ["sysinit.target"];
      };
      mounts.tmp.enable = false;
      targets.getty.wants = ["autovt@tty1.service"];
      user = {
        services.systemd-tmpfiles-setup.wantedBy = ["basic.target"];
        timers = lib.mkMerge [
          (units.timers (started cfg.user.services))
          {systemd-tmpfiles-clean.wantedBy = ["timers.target"];}
        ];
      };

      tmpfiles.settings = {
        "/var/empty".D.mode = "0555";
        "/nix/var/nix/gcroots/views".d.mode = "0755";
        "/nix/var/nix/gcroots/tmp"."R!" = {};
        "/nix/var/nix/temproots"."R!" = {};
        "/tmp"."D!".mode = "1777";
      };
    };

    system.build.units = pkgs.linkFarm "units" {
      "lib/systemd/system" = units.settle {
        scope = "system";
        inherit (config.system) packages;
        units = units.collect cfg;
      };
      "lib/systemd/user" = units.settle {
        scope = "user";
        inherit (config.system) packages;
        units = units.collect cfg.user;
      };
    };

    environment.usr =
      {
        "lib/systemd/system/default.target" = "multi-user.target";
        "lib/tmpfiles.d/00-hull.conf" = pkgs.writeText "00-hull.conf" (
          lib.concatLines rules
        );
      }
      // lib.genAttrs (
        map (name: "lib/tmpfiles.d/${name}.conf") ["credstore" "etc" "polkit-tmpfiles" "provision"]
      ) (
        _: "/dev/null"
      );

    environment.etc =
      lib.mapAttrs' (name: attrs: lib.nameValuePair "systemd/${name}.conf" {text = sections attrs;}) cfg.conf;
  };
}
