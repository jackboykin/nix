let
  lib = import "${inputs.lib}/lib";
  opt = type: default: lib.mkOption {inherit type default;};

  read = file: builtins.fromJSON (builtins.readFile file);
  directory = dir: suffix:
    map (name: dir + "/${name}")
    (builtins.filter (name: builtins.match ".*[.]${suffix}" name != null) (
      builtins.attrNames (builtins.readDir dir)
    ));

  inputs =
    builtins.mapAttrs (_: pin: {
      inherit (pin) version;
      outPath = import ./packages/pin.nix pin;
    })
    (builtins.foldl' (all: file: all // read file) {} (
      directory ./packages/sources "json" ++ [./pins.json]
    ));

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
      specialArgs = {inherit inputs opt;};
      modules =
        directory ./all "nix"
        ++ directory ./${name} "nix"
        ++ extra;
    };
in
  lib.mapAttrs (system []) hosts
  // {
    inherit halfsong workshop;
    tested = more: system ([./test/system.nix] ++ more) "orion" hosts.orion;
  }
