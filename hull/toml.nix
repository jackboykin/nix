lib: let
  inherit (builtins) toJSON;
  key = name:
    if builtins.match "[A-Za-z0-9_-]+" name != null
    then name
    else toJSON name;
  inline = value:
    if lib.isAttrs value && !lib.isDerivation value
    then "{ ${lib.concatStringsSep ", " (lib.mapAttrsToList (name: value: "${key name} = ${inline value}") value)} }"
    else if lib.isList value
    then "[${lib.concatMapStringsSep ", " inline value}]"
    else toJSON value;
  isTable = value: lib.isAttrs value && !lib.isDerivation value;
  isTables = value: lib.isList value && value != [] && lib.all isTable value;
  body = path: table: let
    plain = lib.filterAttrs (_: value: value != null && !isTable value && !isTables value) table;
    at = name: lib.concatMapStringsSep "." key (path ++ [name]);
  in
    lib.concatLines (lib.mapAttrsToList (name: value: "${key name} = ${inline value}") plain)
    + lib.concatStrings (
      lib.mapAttrsToList (name: value: "\n[${at name}]\n${body (path ++ [name]) value}") (
        lib.filterAttrs (_: isTable) table
      )
    )
    + lib.concatStrings (
      lib.mapAttrsToList (
        name: lib.concatMapStrings (value: "\n[[${at name}]]\n${body (path ++ [name]) value}")
      ) (
        lib.filterAttrs (_: isTables) table
      )
    );
in
  body []
