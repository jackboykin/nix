let
  lib = import "${import ./packages/pin.nix sources.orion.lib}/lib";
  opt = type: default: lib.mkOption {inherit type default;};

  sources = import ./packages/sources.nix;
  inputs = builtins.mapAttrs (_: pin: {
    inherit (pin) version;
    outPath = import ./packages/pin.nix pin;
  });

  halfsong = import ./halfsong;
  workshop = import ./packages {
    inherit halfsong;
    inherit (hosts.orion) cpu;
  };

  build = {
    nixos = import ./hull {inherit lib workshop;};
    darwin = import ./hull {
      inherit lib;
      workshop = import ./apple {inherit (hosts.lepus) cpu;};
      parts = ./hull/apple;
    };
  };

  hosts = lib.filterAttrs (_: host: host ? class) (import ./hosts.nix);
  system = extra: name: host:
    build.${host.class} {
      specialArgs = {
        inputs = inputs sources.${name};
        inherit opt;
      };
      modules =
        sources.files ./all "nix"
        ++ sources.files ./${name} "nix"
        ++ extra;
    };
in
  lib.mapAttrs (system []) hosts
  // {
    inherit halfsong workshop;
    tested = more: system ([./test/system.nix] ++ more) "orion" hosts.orion;
  }
