{
  config,
  inputs,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  inherit (config.system) build;
  inherit (config.boot) kernelPackages;
  inherit (config.networking) hostName;
  inherit (pkgs) systemd;
  scripts = opt (types.attrsOf types.lines) {};

  inherit (inputs) nixpkgs;
  release = lib.trivial.release;
  label = "${release}.${lib.substring 0 8 nixpkgs.lastModifiedDate}.${nixpkgs.shortRev}";
  codeName = lib.trivial.codeName;

  osRelease = lib.mapAttrs (_: builtins.toJSON) {
    NAME = "NixOS";
    ID = "nixos";
    VERSION = "${release} (${codeName})";
    VERSION_ID = release;
    VERSION_CODENAME = lib.toLower codeName;
    PRETTY_NAME = "NixOS ${release} (${codeName})";
    BUILD_ID = label;
    LOGO = "nix-snowflake";
    ANSI_COLOR = "0;38;2;126;186;228";
    HOME_URL = "https://nixos.org/";
  };

  tools = lib.makeBinPath (with pkgs; [coreutils findutils gnugrep util-linux]);
  empty = pkgs.runCommand "empty" {} "mkdir $out";

  activate = pkgs.writeShellScript "activate" ''
    set -u
    PATH=${tools}
    umask 0022
    system=@out@
    status=0
    trap 'status=1' ERR

    mkdir -p /usr/bin
    ln -sfn ${pkgs.coreutils}/bin/env /usr/bin/.env && mv /usr/bin/.env /usr/bin/env
    ln -sfn ${pkgs.bashInteractive}/bin/sh /usr/bin/.sh && mv /usr/bin/.sh /usr/bin/sh

    if [ "$(readlink -f /run/current-system/etc)" != "$(readlink -f "$system/etc")" ]; then
      echo "changing /etc..."
      image=$(mktemp -d /run/etc.XXXXXXXXXX)
      mount -t erofs -o ro,nodev,nosuid ${build.etcImage} "$image"
      next=$(mktemp -d /run/etc-next.XXXXXXXXXX)
      mount --bind --make-private "$next" "$next"
      mount -t overlay -o ro,nodev,nosuid,relatime,redirect_dir=on,metacopy=on,lowerdir="$image"::${empty} overlay "$next"
      findmnt /etc --submounts --list --noheadings --kernel --output TARGET | while read -r inside; do
        [ "$inside" = /etc ] || [ ! -e "$next/''${inside#/etc/}" ] || mount --bind "$inside" "$next/''${inside#/etc/}"
      done
      mount --move --beneath "$next" /etc
      umount --lazy --recursive /etc
      umount --lazy "$next"
      rmdir "$next"
      findmnt --type erofs --list --noheadings --kernel --output TARGET | while read -r old; do
        case $old in
          "$image") ;;
          /run/etc | /run/etc.* | /run/nixos-etc-metadata*) umount --lazy "$old" && rmdir "$old" ;;
        esac
      done
    fi

    echo -n ${build.firmware}/lib/firmware > /sys/module/firmware_class/parameters/path
    ln -sfn "$(readlink -f "$system")" /run/current-system
    exit $status
  '';

  bootspec = pkgs.writeText "boot.json" (builtins.toJSON {
    "org.nixos.bootspec.v1" = {
      system = pkgs.stdenv.hostPlatform.system;
      label = "NixOS ${codeName} ${label} (Linux ${kernelPackages.kernel.modDirVersion})";
      inherit (build) kernel;
      inherit (config.boot) kernelParams;
      initrd = "${build.initrd}/initrd";
      toplevel = "@out@";
      init = "@out@/init";
    };
    "org.nixos.specialisation.v1" = {};
    "org.nix-community.lanzaboote".sort_key = "lanza";
    "org.nixos.nixos-init.v1" = {
      firmware = "${build.firmware}/lib/firmware";
      modprobe_binary = "${pkgs.kmod}/bin/modprobe";
      nix_store_mount_opts = ["ro" "nodev" "nosuid"];
      env_binary = "${pkgs.coreutils}/bin/env";
      sh_binary = "${pkgs.bashInteractive}/bin/sh";
      etc_basedir = "${empty}";
      etc_metadata_image = "${build.etcImage}";
    };
  });
in {
  options.system = {
    build = opt (types.lazyAttrsOf types.raw) {};
    installBootLoader = lib.mkOption {type = types.either types.path types.str;};
    extraDependencies = opt (types.listOf types.raw) [];
    userActivationScripts = scripts;
    activationScripts = scripts;
    locales = opt types.package (pkgs.glibcLocales.override {
      allLocales = false;
      locales = ["C.UTF-8/UTF-8" "en_US.UTF-8/UTF-8"];
    });
  };

  config = {
    assertions = [
      {
        assertion = config.system.activationScripts == {};
        message = "hull runs no activation scripts: make ${toString (lib.attrNames config.system.activationScripts)} a unit";
      }
    ];

    environment.etc.os-release.text = lib.concatLines (
      lib.mapAttrsToList (key: value: "${key}=${value}") osRelease
    );

    systemd.user.services.nixos-activation = {
      description = "Set up the user's home";
      wantedBy = ["default.target"];
      unitConfig.ConditionUser = "!@system";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = lib.concatLines (lib.attrValues config.system.userActivationScripts);
    };

    system.build.toplevel =
      pkgs.runCommand "nixos-system-${hostName}-${label}" {
        __structuredAttrs = true;
        preferLocalBuild = true;
        allowSubstitutes = false;
        nativeBuildInputs = [pkgs.makeWrapper];
        inherit (config.system) extraDependencies;
      } ''
        mkdir -p $out/bin
        cp ${systemd}/lib/systemd/systemd $out/init
        ln -s ${build.etc}/etc $out/etc
        ln -s ${config.system.path} $out/sw
        ln -s ${systemd} $out/systemd
        ln -s ${build.kernel} $out/kernel
        ln -s ${build.modulesTree} $out/kernel-modules
        ln -s ${build.initrd}/initrd $out/initrd
        ln -s ${build.firmware}/lib/firmware $out/firmware
        echo -n "${toString config.boot.kernelParams}" > $out/kernel-params
        echo -n "systemd ${toString systemd.interfaceVersion}" > $out/init-interface-version
        echo -n "${label}" > $out/nixos-version
        echo -n "${pkgs.stdenv.hostPlatform.system}" > $out/system
        printf '%s\n' "''${extraDependencies[@]}" > $out/extra-dependencies
        substitute ${bootspec} $out/boot.json --subst-var out
        substitute ${activate} $out/activate --subst-var out
        printf '#!${pkgs.runtimeShell}\n' > $out/dry-activate
        chmod +x $out/activate $out/dry-activate
        makeWrapper ${lib.getExe pkgs.switch-to-configuration-ng} $out/bin/switch-to-configuration \
          --set OUT $out \
          --set TOPLEVEL $out \
          --set DISTRO_ID nixos \
          --set INSTALL_BOOTLOADER ${config.system.installBootLoader} \
          --set PRE_SWITCH_CHECK ${pkgs.coreutils}/bin/true \
          --set LOCALE_ARCHIVE ${config.system.locales}/lib/locale/locale-archive \
          --set SYSTEMD ${systemd}
      '';
  };
}
