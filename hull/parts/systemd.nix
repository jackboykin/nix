{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  units = import ../units.nix {inherit lib opt pkgs;};
  upstream = lib.importJSON ../upstream.json;
  cfg = config.systemd;
  packages = opt (types.listOf types.package) [];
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
        inherit packages;
        inherit conf;
        user = units.options // {inherit packages;};
        tmpfiles = {
          packages = opt (types.listOf types.package) [];
          rules = opt (types.listOf types.str) [];
          settings = opt (types.attrsOf (types.attrsOf (types.submodule {
            options = lib.genAttrs ["mode" "user" "group" "age" "argument"] (_: opt types.str "-");
          }))) {};
        };
      };
    boot.kernel.sysctl = opt (types.attrsOf (types.either types.int types.str)) {};
  };

  config = {
    systemd = {
      timers = units.timers (started cfg.services);

      conf = {
        system.Manager.DefaultEnvironment = "TZDIR=/etc/zoneinfo LOCALE_ARCHIVE=/run/current-system/sw/lib/locale/locale-archive";
        coredump.Coredump = {};
        oomd.OOM = {};
        sleep.Sleep = {};
      };

      services = {
        "user@".restartIfChanged = false;
        "user-runtime-dir@".restartIfChanged = false;
        systemd-user-sessions.restartIfChanged = false;
        systemd-logind.reloadIfChanged = true;
        systemd-journald = {
          stopIfChanged = false;
          restartTriggers = [config.environment.etc."systemd/journald.conf".source];
        };
        systemd-udevd = {
          notSocketActivated = true;
          stopIfChanged = false;
          restartTriggers = [config.environment.etc."udev/rules.d".source];
        };
        systemd-sysctl.restartTriggers = [config.environment.etc."sysctl.d/60-hull.conf".source];

        "modprobe@".serviceConfig.ExecSearchPath = "${pkgs.kmod}/bin";
        "systemd-makefs@" = {
          dropin = true;
          path = config.system.fsPackages;
        };
        kmod-static-nodes.unitConfig.ConditionFileNotEmpty = [
          ""
          "/run/booted-system/kernel-modules/lib/modules/%v/modules.devname"
        ];
        systemd-modules-load = {
          wantedBy = ["multi-user.target"];
          serviceConfig.SuccessExitStatus = "0 1";
        };
        systemd-coredumpd.wantedBy = ["sysinit.target"];
        systemd-oomd.wantedBy = ["multi-user.target"];
        systemd-pstore.wantedBy = ["sysinit.target"];

        systemd-tmpfiles-resetup = {
          description = "Make volatile files anew after a switch";
          requiredBy = ["sysinit-reactivation.target"];
          after = ["local-fs.target"];
          before = ["sysinit-reactivation.target" "shutdown.target"];
          conflicts = ["shutdown.target"];
          restartTriggers = [config.environment.etc."tmpfiles.d".source];
          unitConfig.DefaultDependencies = false;
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart = "${pkgs.systemd}/bin/systemd-tmpfiles --create --remove --exclude-prefix=/dev";
            SuccessExitStatus = "DATAERR CANTCREAT";
          };
        };
      };
      targets = {
        getty.wants = ["autovt@tty1.service"];
        local-fs.unitConfig.X-StopOnReconfiguration = true;
        remote-fs = {
          wantedBy = ["multi-user.target"];
          unitConfig.X-StopOnReconfiguration = true;
        };
        sysinit-reactivation.description = "Units of early boot, started anew by a switch";
      };
      sockets.systemd-journald-audit.wantedBy = ["systemd-journald.service" "sockets.target"];
      user = {
        services.systemd-tmpfiles-setup.wantedBy = ["basic.target"];
        timers = lib.mkMerge [
          (units.timers (started cfg.user.services))
          {systemd-tmpfiles-clean.wantedBy = ["timers.target"];}
        ];
      };

      tmpfiles.settings = {
        "/run/lock".d.mode = "0755";
        "/run/keys".d.mode = "0750";
        "/var/empty".D.mode = "0555";
        "/nix/var/nix/gcroots/current-system"."L+".argument = "/run/current-system";
        "/nix/var/nix/gcroots/booted-system"."L+".argument = "/run/booted-system";
        "/nix/var/nix/gcroots/tmp"."R!" = {};
        "/nix/var/nix/temproots"."R!" = {};
        "/tmp"."D!".mode = "1777";
      };
    };

    environment.etc =
      {
        "systemd/system".source = units.build {
          name = "system-units";
          scope = "system";
          upstream = upstream.system;
          inherit (cfg) packages;
          units = units.collect cfg;
          links = {
            "default.target" = "multi-user.target";
            "ctrl-alt-del.target" = "reboot.target";
          };
        };
        "systemd/user".source = units.build {
          name = "user-units";
          scope = "user";
          upstream = upstream.user;
          packages = cfg.packages ++ cfg.user.packages;
          units = units.collect cfg.user;
        };
        "systemd/system-generators".source = pkgs.runCommand "generators" {} ''
          mkdir $out
          for package in ${toString cfg.packages}; do
            for generator in "$package"/lib/systemd/system-generators/*; do
              [ ! -e "$generator" ] || ln -s "$generator" $out
            done
          done
        '';
        "systemd/system-environment-generators/env-generator".source = "${pkgs.nixos-init}/bin/env-generator";
        "systemd/generator-environment.json".text = builtins.toJSON {
          PATH = lib.makeBinPath (config.system.fsPackages ++ [pkgs.util-linux]);
        };
        "systemd/system-preset/00-hull.preset".text = "ignore *\n";
        "systemd/user-preset/00-hull.preset".text = "ignore *\n";

        "tmpfiles.d".source = pkgs.symlinkJoin {
          name = "tmpfiles.d";
          paths =
            map (package: "${package}/lib/tmpfiles.d") cfg.tmpfiles.packages
            ++ [
              (pkgs.linkFarm "tmpfiles" (
                lib.genAttrs [
                  "home.conf"
                  "journal-nocow.conf"
                  "static-nodes-permissions.conf"
                  "systemd-nologin.conf"
                  "systemd-tmp.conf"
                  "systemd.conf"
                  "tmp.conf"
                  "var.conf"
                  "x11.conf"
                ] (name: "${pkgs.systemd}/example/tmpfiles.d/${name}")
                // {"00-hull.conf" = pkgs.writeText "00-hull.conf" (lib.concatLines (cfg.tmpfiles.rules ++ rules));}
              ))
            ];
        };

        "sysctl.d/50-default.conf".source = "${pkgs.systemd}/example/sysctl.d/50-default.conf";
        "sysctl.d/50-coredump.conf".source = "${pkgs.systemd}/example/sysctl.d/50-coredump.conf";
        "sysctl.d/60-hull.conf".text = lib.concatLines (
          lib.mapAttrsToList (key: value: "${key}=${toString value}") config.boot.kernel.sysctl
        );
      }
      // lib.mapAttrs' (name: attrs: lib.nameValuePair "systemd/${name}.conf" {text = sections attrs;}) cfg.conf;
  };
}
