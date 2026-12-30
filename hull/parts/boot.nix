{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  units = import ../units.nix {inherit lib opt pkgs;};
  cfg = config.boot;
  inherit (cfg) initrd;
  strings = opt (types.listOf types.str) [];
  packages = opt (types.listOf types.package) [];
  inherit (pkgs) systemd nixos-init;
  inherit (systemd) util-linux kmod;

  fstab = mounts:
    lib.concatLines (
      lib.mapAttrsToList (
        where: fs: "${fs.device} ${where} ${fs.fsType} ${lib.concatStringsSep "," fs.options} 0 0"
      )
      mounts
    );
  rootFstab = pkgs.writeText "initrd-fstab" (
    fstab (lib.filterAttrs (_: fs: lib.elem "x-initrd.mount" fs.options) config.fileSystems)
  );

  modulesTree = pkgs.aggregateModules (
    [(lib.getOutput "modules" cfg.kernelPackages.kernel)] ++ cfg.extraModulePackages
  );
  firmware = pkgs.buildEnv {
    name = "firmware";
    paths = map pkgs.compressFirmwareZstd config.hardware.firmware;
    pathsToLink = ["/lib/firmware"];
  };
  modules = pkgs.makeModulesClosure {
    rootModules = initrd.availableKernelModules ++ initrd.kernelModules;
    kernel = modulesTree;
    inherit firmware;
    allowMissing = true;
  };

  bin = pkgs.buildEnv {
    name = "initrd-bin";
    paths = map lib.getBin (
      [pkgs.coreutils pkgs.bashInteractive systemd kmod pkgs.lvm2] ++ initrd.bin
    );
    pathsToLink = ["/bin"];
    ignoreCollisions = true;
    postBuild = "ln -sf ${util-linux}/bin/{mount,umount,fsck} $out/bin";
  };

  mapper = pkgs.runCommand "device-mapper-rules" {} ''
    install -Dm444 ${pkgs.lvm2}/lib/udev/rules.d/{10-dm,13-dm-disk,95-dm-notify}.rules -t $out/lib/udev/rules.d
  '';

  crypttab = name: disk: "${name} ${disk.device} ${disk.key} ${lib.concatStringsSep "," disk.options}";
  contents = {
    "/init" = "${systemd}/lib/systemd/systemd";
    "/lib" = "${modules}/lib";
    "/usr/bin" = "${bin}/bin";
    "/etc/systemd/system" = units.build {
      name = "initrd-units";
      scope = "system";
      upstream = (lib.importJSON ../upstream.json).initrd;
      inherit (initrd) packages;
      units = units.collect initrd.systemd;
      links."default.target" = "initrd.target";
    };
    "/etc/systemd/system.conf" = pkgs.writeText "system.conf" (units.section "Manager" {
      DefaultEnvironment = "PATH=/bin";
      ManagerEnvironment = "PATH=/bin SYSTEMD_SYSROOT_FSTAB=${rootFstab}";
    });
    "/etc/udev/rules.d" = config.services.udev.build {
      name = "initrd-udev-rules";
      path = "/bin";
      packages = [
        systemd
        mapper
        (pkgs.writeTextDir "lib/udev/rules.d/99-local.rules" ''
          SUBSYSTEM=="block", KERNEL=="dm-[0-9]*", ACTION=="add|change", OPTIONS+="db_persist"
        '')
      ];
    };
    "/etc/crypttab" = pkgs.writeText "crypttab" (
      lib.concatLines (lib.mapAttrsToList crypttab initrd.luks)
    );
    "/etc/modules-load.d/hull.conf" = pkgs.writeText "modules" (
      lib.concatLines initrd.kernelModules
    );
    "/etc/sysctl.d/hull.conf" = pkgs.writeText "sysctl" "kernel.modprobe = /bin/modprobe\n";
    "/etc/modprobe.d/systemd.conf" = "${systemd}/lib/modprobe.d/systemd.conf";
    "/etc/passwd" = pkgs.writeText "passwd" "root:x:0:0::/root:/bin/bash\nnobody:x:65534:65534::/var/empty:/bin/false\n";
    "/etc/shadow" = pkgs.writeText "shadow" "root:*:::::::\n";
    "/etc/group" = pkgs.writeText "group" (lib.concatLines (
      map (group: "${group.name}:x:${toString group.gid}:") (lib.attrValues config.users.groups)
    ));
    "/etc/hostname" = pkgs.writeText "hostname" "${config.networking.hostName}\n";
    "/etc/vconsole.conf" = pkgs.writeText "vconsole.conf" "KEYMAP=us\n";
    "/etc/kbd/keymaps" = "${systemd.kbd}/share/keymaps";
    "/etc/os-release" = config.environment.etc.os-release.source;
    "/etc/initrd-release" = config.environment.etc.os-release.source;
  };

  commands = unit:
    map (command: lib.head (lib.splitString " " "${toString command}")) (
      lib.concatMap (key: lib.toList (unit.serviceConfig.${key} or [])) ["ExecStart" "ExecCondition"]
    );
  store =
    map (path: "${systemd}/${path}") [
      "bin/systemd-cryptsetup"
      "bin/systemd-tty-ask-password-agent"
      "lib/cryptsetup/libcryptsetup-token-systemd-tpm2.so"
      "lib/systemd/system-generators/systemd-cryptsetup-generator"
      "lib/systemd/system-generators/systemd-debug-generator"
      "lib/systemd/system-generators/systemd-fstab-generator"
      "lib/systemd/system-generators/systemd-tpm2-generator"
      "lib/systemd/systemd-bsod"
      "lib/systemd/systemd-executor"
      "lib/systemd/systemd-fsck"
      "lib/systemd/systemd-journald"
      "lib/systemd/systemd-makefs"
      "lib/systemd/systemd-modules-load"
      "lib/systemd/systemd-pcrextend"
      "lib/systemd/systemd-remount-fs"
      "lib/systemd/systemd-shutdown"
      "lib/systemd/systemd-sulogin-shell"
      "lib/systemd/systemd-sysctl"
      "lib/systemd/systemd-sysroot-fstab-check"
      "lib/systemd/systemd-tpm2-setup"
      "lib/systemd/systemd-udevd"
      "lib/systemd/systemd-vconsole-setup"
      "lib/udev"
    ]
    ++ [
      "${systemd.kbd}/bin/loadkeys"
      "${systemd.kbd}/bin/setfont"
      "${util-linux}/bin/sulogin"
      "${pkgs.bashNonInteractive}/bin"
      "${pkgs.tpm2-tss}"
      "${pkgs.glibc}/lib/libnss_files.so.2"
      "${rootFstab}"
      "${bin}"
    ]
    ++ lib.filter (lib.hasPrefix builtins.storeDir) (
      lib.concatMap commands (lib.attrValues initrd.systemd.services)
    )
    ++ map toString initrd.store;
  input = source: {
    inherit source;
    dlopen = {
      usePriority = "recommended";
      features = [];
    };
  };

  needed = {
    before = ["initrd-fs.target"];
    requiredBy = ["initrd-fs.target"];
    unitConfig.DefaultDependencies = false;
  };
  image = {
    requires = ["initrd-find-etc.service"];
    after = ["initrd-find-etc.service"];
  };
in {
  options = {
    fileSystems = opt (types.attrsOf (types.submodule {
      options = {
        device = lib.mkOption {type = types.str;};
        fsType = lib.mkOption {type = types.str;};
        options = strings;
      };
    })) {};
    hardware.firmware = packages;
    boot = {
      kernelPackages = lib.mkOption {type = types.raw;};
      kernelParams = strings;
      kernelModules = strings;
      extraModulePackages = packages;
      initrd = {
        availableKernelModules = strings;
        kernelModules = strings;
        bin = packages;
        store = opt (types.listOf (types.either types.package types.str)) [];
        inherit packages;
        prepend = strings;
        systemd = units.options;
        contents = opt (types.attrsOf (types.either types.path types.str)) {};
        luks = opt (types.attrsOf (types.submodule {
          options = {
            device = lib.mkOption {type = types.str;};
            key = opt types.str "-";
            options = strings;
          };
        })) {};
      };
    };
  };

  config = {
    boot = {
      kernelParams = ["root=fstab" "loglevel=4" "lsm=landlock,yama,bpf"];
      initrd = {
        inherit contents;
        availableKernelModules = [
          "autofs"
          "dm_crypt"
          "dm_mod"
          "efivarfs"
          "erofs"
          "loop"
          "overlay"
          "tpm-crb"
          "tpm-tis"
        ];
        systemd = {
          services = {
            initrd-find-etc = {
              description = "Find the image of /etc";
              requiredBy = ["initrd-fs.target"];
              unitConfig = {
                DefaultDependencies = false;
                RequiresMountsFor = "/sysroot/nix/store";
              };
              serviceConfig = {
                Type = "oneshot";
                RemainAfterExit = true;
                ExecStart = "${nixos-init}/bin/find-etc";
              };
            };
            machine-id = {
              description = "Give the sealed /etc the machine's own id";
              wantedBy = ["initrd-fs.target"];
              before = ["initrd-fs.target"];
              after = ["sysroot-etc.mount" "sysroot.mount"];
              requires = ["sysroot-etc.mount"];
              unitConfig.DefaultDependencies = false;
              serviceConfig = {
                Type = "oneshot";
                ExecStart = lib.getExe (pkgs.writeShellScriptBin "machine-id" ''
                  set -e
                  PATH=/bin
                  id=/sysroot/var/lib/machine-id
                  if [ ! -s "$id" ]; then
                    mkdir -p /sysroot/var/lib
                    old=$(cat /sysroot/.rw-etc/upper/machine-id 2>/dev/null) || true
                    new=$(cat /proc/sys/kernel/random/uuid)
                    echo "''${old:-''${new//-/}}" > "$id.new"
                    chmod 444 "$id.new"
                    mv "$id.new" "$id"
                  fi
                  mount --bind "$id" /sysroot/etc/machine-id
                '');
              };
            };
            initrd-switch-root.serviceConfig.ExecStart = ["" "${nixos-init}/bin/initrd-init"];
            panic-on-fail = {
              wantedBy = ["emergency.target"];
              unitConfig = {
                DefaultDependencies = false;
                ConditionKernelCommandLine = "boot.panic_on_fail";
              };
              serviceConfig = {
                Type = "oneshot";
                ExecStart = "${pkgs.coreutils}/bin/echo c";
                StandardOutput = "file:/proc/sysrq-trigger";
              };
            };
            "modprobe@".serviceConfig.ExecSearchPath = "/bin";
            systemd-tmpfiles-setup.serviceConfig.ExecStart = [
              ""
              "systemd-tmpfiles --create --remove --boot --exclude-prefix=/dev --exclude-prefix=/sysroot"
            ];
          };
          sockets.systemd-pcrextend.wantedBy = ["sockets.target"];
          mounts = {
            sysroot-run =
              needed
              // {
                mountConfig = {
                  What = "/run";
                  Where = "/sysroot/run";
                  Options = "rbind";
                };
              };
            run-etc =
              needed
              // image
              // {
                mountConfig = {
                  What = "/etc-metadata-image";
                  Where = "/run/etc";
                  Type = "erofs";
                  Options = "loop,ro,nodev,nosuid";
                };
              };
            sysroot-etc =
              needed
              // image
              // {
                unitConfig = {
                  DefaultDependencies = false;
                  RequiresMountsFor = "/sysroot /run/etc";
                };
                mountConfig = {
                  What = "overlay";
                  Where = "/sysroot/etc";
                  Type = "overlay";
                  Options = "ro,nodev,nosuid,relatime,redirect_dir=on,metacopy=on,lowerdir=/run/etc::/etc-basedir";
                };
              };
          };
        };
      };
    };

    services.udev.packages = [mapper];
    environment.etc = {
      fstab.text = fstab config.fileSystems;
      mtab.source = "/proc/mounts";
      "modules-load.d/hull.conf".text = lib.concatLines cfg.kernelModules;
      "modprobe.d/firmware.conf".text = "options firmware_class path=${firmware}/lib/firmware\n";
      machine-id = {
        text = "";
        mode = "0444";
      };
      "vconsole.conf".text = "KEYMAP=us\n";
      kbd.source = "${pkgs.kbd}/share";
    };

    system.build = {
      inherit firmware modulesTree;
      kernel = "${cfg.kernelPackages.kernel}/bzImage";
      initrd = pkgs.makeInitrdNG {
        name = "initrd-${cfg.kernelPackages.kernel.name}";
        compressor = "zstd";
        inherit (initrd) prepend;
        symlinks = {
          "/bin" = "usr/bin";
          "/sbin" = "usr/bin";
          "/usr/sbin" = "bin";
        };
        contents =
          lib.mapAttrsToList (target: source: input "${source}" // {inherit target;}) initrd.contents
          ++ map input store;
      };
    };
  };
}
