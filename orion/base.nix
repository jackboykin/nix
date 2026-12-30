{
  inputs,
  lib,
  pkgs,
  ...
}: let
  certificates = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
in {
  environment = {
    systemPackages = [pkgs.sbctl];
    etc = {
      localtime.source = "/etc/zoneinfo/America/Chicago";
      "ssl/cert.pem".source = certificates;
      "ssl/certs/ca-bundle.crt".source = certificates;
      "ssl/certs/ca-certificates.crt".source = certificates;
      "ssl/trust-source".source = "${pkgs.cacert.p11kit}/etc/ssl/trust-source";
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
    variables.NIX_PATH = "nixpkgs=flake:nixpkgs";
  };

  users.users = {
    systemd-coredump = {};
    systemd-oom = {};
  };

  systemd = {
    conf.journald.Journal = {
      Audit = "keep";
      SystemMaxUse = "256M";
    };
    slices = {
      system.sliceConfig = {
        ManagedOOMMemoryPressure = "kill";
        ManagedOOMMemoryPressureLimit = "80%";
      };
      user.sliceConfig = {
        ManagedOOMMemoryPressure = "kill";
        ManagedOOMMemoryPressureLimit = "60%";
        ManagedOOMSwap = "kill";
      };
    };
    user.slices = lib.genAttrs ["app" "background"] (_: {
      sliceConfig = {
        ManagedOOMMemoryPressure = "kill";
        ManagedOOMMemoryPressureLimit = "80%";
      };
    });
  };
}
