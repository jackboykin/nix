# What programs of Apple's read: a domain, a key, and a value. `defaults` knows them by their type
{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  value = value:
    if lib.isBool value
    then "-bool ${lib.boolToString value}"
    else if lib.isInt value
    then "-int ${toString value}"
    else if lib.isFloat value
    then "-float ${builtins.toJSON value}"
    else "-string ${lib.escapeShellArg value}";
in {
  options.system.defaults = opt (types.attrsOf (types.attrsOf (types.oneOf [types.bool types.int types.float types.str]))) {};

  config.system = {
    content.defaults = pkgs.writeText "defaults" (lib.concatLines (lib.concatLists (
      lib.mapAttrsToList (domain: lib.mapAttrsToList (key: one: "${domain} ${key} ${value one}")) config.system.defaults
    )));

    activate = ''
      if ! cmp -s "$old/defaults" "$new/defaults"; then
        { cat "$old/defaults" "$new/defaults" 2>/dev/null || true; } | cut -d' ' -f1,2 | sort | uniq -u | while read -r domain key; do
          grep -q "^$domain $key " "$new/defaults" || as_user defaults delete "$domain" "$key" </dev/null || true
        done
        while read -r line; do eval "as_user defaults write $line" </dev/null; done <"$new/defaults"
        killall -qu ${config.system.primaryUser} Dock || true
      fi
    '';
  };
}
