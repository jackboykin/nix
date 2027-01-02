{
  lib,
  workshop,
  parts ? ./parts,
}: args: let
  each = map (name: parts + "/${name}") (
    lib.filter (lib.hasSuffix ".nix") (lib.attrNames (builtins.readDir parts))
  );
  system = lib.evalModules {
    specialArgs = args.specialArgs // {inherit workshop;};
    modules = args.modules ++ each;
  };
  failed = lib.filter (check: !check.assertion) system.config.assertions;
in
  system
  // {
    inherit workshop;
    inherit (system._module.args) pkgs;
    config =
      lib.throwIf (failed != []) ''
        ${lib.concatMapStringsSep "\n" (check: "- ${check.message}") failed}''
      system.config;
  }
