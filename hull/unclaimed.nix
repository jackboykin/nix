{
  lib,
  evaluate,
  system,
}: let
  again = evaluate {
    specialArgs = system._module.args // {inherit (system) config options;};
    modules = [
      {
        _module.freeformType = lib.mkOptionType {
          name = "unclaimed";
          merge = _: unclaimed: {inherit unclaimed;};
        };
      }
    ];
  };

  leaves = depth: path: value:
    lib.concatMap (value:
      if depth > 0 && lib.isAttrs value && !lib.isDerivation value
      then lib.concatLists (lib.mapAttrsToList (name: leaves (depth - 1) (path ++ [name])) value)
      else [(lib.concatStringsSep "." path)])
    (lib.modules.dischargeProperties value);
in
  lib.concatMap (def:
    map (path: {
      inherit path;
      file = toString def.file;
    }) (leaves 4 [] def.value))
  again.config.unclaimed or []
