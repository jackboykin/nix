{
  inputs,
  lib,
}: args: let
  root = "${inputs.nixpkgs}/nixos/modules/";
  path = module: lib.removePrefix root (toString module);
  file = builtins.getEnv "KEEP";
  listed = lib.importJSON (
    if file == ""
    then ./modules.json
    else file
  );
  known = lib.genAttrs listed (_: null);

  stock = import "${root}module-list.nix";
  named = module: builtins.isPath module || builtins.isString module;
  kept = lib.filter (module: !named module || known ? ${path module}) stock;
  stale = lib.subtractLists (map path (lib.filter named stock)) listed;

  parts = map (name: ./parts + "/${name}") (
    lib.filter (lib.hasSuffix ".nix") (lib.attrNames (builtins.readDir ./parts))
  );

  evaluate = extra:
    lib.nixosSystem {
      specialArgs = args.specialArgs // extra.specialArgs or {};
      baseModules = kept;
      modules = args.modules ++ parts ++ [{_module.check = false;}] ++ extra.modules or [];
    };
  system = evaluate {};

  ignored = lib.importJSON ./ignored.json;
  covered = path: lib.any (prefix: path == prefix || lib.hasPrefix "${prefix}." path) ignored;
  unclaimed = lib.filter (def: !covered def.path) (
    import ./unclaimed.nix {inherit lib evaluate system;}
  );
  say = def: "  ${def.path}  <- ${path def.file}";
in
  assert lib.assertMsg (stale == []) "hull: nixpkgs no longer has ${toString stale}";
    system
    // {
      inherit unclaimed;
      config = lib.recursiveUpdateUntil (path: _: _: path == ["system" "build" "toplevel"]) system.config {
        system.build.toplevel =
          lib.throwIf (unclaimed != []) ''
            hull: no module takes these settings. Keep one that does, or name them in ignored.json:
            ${lib.concatMapStringsSep "\n" say unclaimed}''
          system.config.system.build.toplevel;
      };
    }
