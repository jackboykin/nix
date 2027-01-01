{
  inputs,
  lib,
  pkgs,
  ...
}: let
  lzbt = inputs.lanzaboote.packages.${pkgs.stdenv.hostPlatform.system}.lzbt;
  # stel flips only to surfaces of the size the firmware left; drop once stel sets the scaler
  loader = pkgs.writeText "loader.conf" ''
    console-mode max
    default nixos-*
    editor true
    timeout 0
  '';
  cosmos = pkgs.runCommand "scx_cosmos" {} "install -D ${pkgs.scx.rustscheds}/bin/scx_cosmos -t $out/bin";
  keys = "/var/lib/sbctl/keys/db/db";
in {
  boot = {
    kernelPackages = pkgs.linuxPackagesFor pkgs.linux-orion;
    kernelParams = [
      "SYSTEMD_DEFAULT_MOUNT_RATE_LIMIT_BURST=50"
      "boot.panic_on_fail"
      "panic=10"
    ];
  };

  system.installBootLoader = pkgs.writeShellScript "sign-and-install" ''
    set -e
    export PATH=${pkgs.systemd}/lib/systemd:$PATH
    exec ${lib.getExe' lzbt "lzbt"} install \
      --system ${pkgs.stdenv.hostPlatform.system} \
      --systemd ${pkgs.systemd} \
      --systemd-boot-loader-config ${loader} \
      --configuration-limit 0 \
      --allow-unsigned false \
      --bootcounting-initial-tries 3 \
      --public-key ${keys}.pem \
      --private-key ${keys}.key \
      --protected-system /run/booted-system \
      /boot /nix/var/nix/profiles/system-*-link
  '';

  systemd = {
    conf.system.Manager = {
      RuntimeWatchdogSec = "30s";
      DefaultIOAccounting = false;
      DefaultIPAccounting = false;
      DefaultMemoryZSwapWriteback = false;
    };
    services = {
      systemd-boot-random-seed.serviceConfig.Environment = ["SYSTEMD_ESP_PATH=/boot"];
      scx = {
        description = "Scheduler";
        wantedBy = ["multi-user.target"];
        serviceConfig = {
          ExecStart = "${cosmos}/bin/scx_cosmos";
          Restart = "always";
        };
      };
    };
  };
}
