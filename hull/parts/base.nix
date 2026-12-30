{
  config,
  inputs,
  pkgs,
  ...
}: let
  mapper = pkgs.runCommand "device-mapper-rules" {} ''
    install -Dm444 ${pkgs.lvm2}/lib/udev/rules.d/{10-dm,13-dm-disk,95-dm-notify}.rules -t $out/lib/udev/rules.d
  '';
  locales = pkgs.glibcLocales.override {
    allLocales = false;
    locales = ["C.UTF-8/UTF-8" "en_US.UTF-8/UTF-8"];
  };
in {
  boot = {
    kernelParams = ["lsm=landlock,yama,bpf"];
    initrd = {
      services.udev = {
        packages = [mapper];
        binPackages = [pkgs.lvm2.bin];
      };
      systemd = {
        initrdBin = [pkgs.lvm2.bin];
        storePaths = ["${config.systemd.package}/lib/udev/fido_id"];
      };
    };
  };

  services = {
    udev.packages = [mapper];
    zram-generator = {
      enable = true;
      settings.zram0 = {
        compression-algorithm = "zstd";
        zram-size = "ram / 2";
      };
    };
  };

  security.wrappers.fusermount3 = {
    setuid = true;
    owner = "root";
    group = "root";
    source = "${pkgs.fuse3}/bin/fusermount3";
  };

  systemd.tmpfiles.settings.tmp."/tmp"."D!".mode = "1777";

  environment = {
    systemPackages = [locales pkgs.kmod pkgs.man-db pkgs.nftables];
    etc = {
      "locale.conf".text = "LANG=en_US.UTF-8\n";
      "man_db.conf".text = "MANPATH_MAP /run/current-system/sw/bin /run/current-system/sw/share/man\n";
      "nix/registry.json".text = builtins.toJSON {
        version = 2;
        flakes = [
          {
            exact = true;
            from = {
              id = "nixpkgs";
              type = "indirect";
            };
            to = {
              type = "path";
              path = "${inputs.nixpkgs}";
            };
          }
        ];
      };
    };
    variables = {
      GTK_A11Y = "none";
      LANG = "en_US.UTF-8";
      LOCALE_ARCHIVE = "/run/current-system/sw/lib/locale/locale-archive";
      NO_AT_BRIDGE = "1";
    };
    profileRelativeSessionVariables.TERMINFO_DIRS = ["/share/terminfo"];
  };
}
