{
  lib,
  pkgs,
  ...
}: let
  answers = builtins.fromJSON (builtins.readFile ./absent.json);
  no = path: value:
    lib.setAttrByPath path (lib.mkOption {
      type = lib.mkOptionType {
        name = "absent";
        merge = loc: defs:
          lib.throwIfNot (lib.all (def: def.value == value) defs)
          "hull: ${lib.showOption loc} is fixed by absent.json, and something disagrees: ${lib.options.showDefs defs}"
          value;
      };
      default = value;
    });
in {
  options = lib.foldl' lib.recursiveUpdate {} (
    lib.mapAttrsToList (path: no (lib.splitString "." path)) answers
  );

  config.services.udev.packages = [pkgs.libinput.out];
}
