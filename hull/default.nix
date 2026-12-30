{lib}: args: let
  parts = map (name: ./parts + "/${name}") (
    lib.filter (lib.hasSuffix ".nix") (lib.attrNames (builtins.readDir ./parts))
  );
  system = lib.evalModules {
    specialArgs =
      args.specialArgs
      // {opt = type: default: lib.mkOption {inherit type default;};};
    modules = args.modules ++ parts;
  };
  failed = lib.filter (check: !check.assertion) system.config.assertions;
in
  system
  // {
    inherit (system._module.args) pkgs;
    config =
      lib.throwIf (failed != []) ''
        ${lib.concatMapStringsSep "\n" (check: "- ${check.message}") failed}''
      system.config;
  }
