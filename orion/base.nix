{
  inputs,
  lib,
  pkgs,
  ...
}: let
  certificates = "${pkgs.ca-certificates}/share/ca-certificates/ca-certificates.crt";
in {
  environment = {
    systemPackages = [pkgs.sbctl];
    etc = {
      localtime.source = "/usr/share/zoneinfo/America/Chicago";
      "ssl/cert.pem".source = certificates;
      "ssl/certs/ca-certificates.crt".source = certificates;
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
    sessionVariables.NIX_PATH = "nixpkgs=flake:nixpkgs";
  };

  services.udev.extraRules = ''
    SUBSYSTEM=="sound|video4linux|media", OWNER="jack"
    TAG=="security-device|uaccess", OWNER="jack"
    ENV{ID_INPUT_JOYSTICK}=="1", OWNER="jack"
  '';

  users.users = {
    systemd-coredump = {};
    systemd-oom = {};
  };

  systemd = {
    conf.journald.Journal.SystemMaxUse = "256M";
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
