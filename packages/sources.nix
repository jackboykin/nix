# Where everything comes from, by name
let
  inherit (builtins) attrNames concatStringsSep filter foldl' fromJSON intersectAttrs map match readDir readFile;
  read = file: fromJSON (readFile file);
in rec {
  # sets that share no name. Where two say the same one, neither would know of the other
  once = foldl' (all: more: let
    twice = attrNames (intersectAttrs all more);
  in
    if twice == []
    then all // more
    else throw "said twice: ${concatStringsSep " " twice}") {};
  # what lists there are, as paths, each of which Nix reads
  files = dir: suffix: map (name: dir + "/${name}") (filter (name: match ".*[.]${suffix}" name != null) (attrNames (readDir dir)));

  orion = once (map read (files ./sources "json"));
  # the same, but for what the Mac gets from elsewhere, or alone
  lepus = orion // read ../apple/pins.json;
}
