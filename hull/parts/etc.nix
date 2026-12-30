{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;

  file = {
    name,
    config,
    ...
  }: {
    options = {
      text = opt (types.nullOr types.lines) null;
      source = opt (types.either types.path types.str) (
        if config.text == null
        then throw "etc.${name}: give it a text or a source"
        else pkgs.writeText "etc-${lib.replaceStrings ["/"] ["-"] name}" config.text
      );
      mode = opt types.str "symlink";
    };
  };

  files = config.environment.etc;
  parents = path: let
    up = dirOf path;
  in
    lib.optionals (up != ".") (parents up ++ [up]);
  escape = lib.replaceStrings ["\\" "\n" "\t" " " "="] ["\\\\" "\\n" "\\t" "\\x20" "\\x3d"];

  directory = path: "/${path} 4096 40755 1 0 0 0 1.0 - - -";
  entry = path: file:
    if file.mode == "symlink"
    then "/${path} 100 120777 1 0 0 0 1.0 ${escape "${file.source}"} - -"
    else if file.text != null && lib.stringLength file.text <= 4096
    then "/${path} ${toString (lib.stringLength file.text)} 10${file.mode} 1 0 0 0 1.0 - ${
      if file.text == ""
      then "-"
      else escape file.text
    } -"
    else throw "etc.${path}: only a text up to 4096 bytes can be a real file";
in {
  options.environment.etc = opt (types.attrsOf (types.submodule file)) {};

  config = {
    system.build = {
      etc = pkgs.linkFarm "etc" (
        lib.mapAttrs' (path: file: lib.nameValuePair "etc/${path}" file.source) files
      );
      etcImage = pkgs.runCommand "etc.erofs" {nativeBuildInputs = with pkgs; [composefs erofs-utils];} ''
        mkcomposefs --from-file ${pkgs.writeText "etc.dump" (lib.concatLines (
          ["/ 4096 40755 1 0 0 0 0.0 - - -"]
          ++ lib.attrValues (
            lib.genAttrs (lib.concatMap parents (lib.attrNames files)) directory
            // lib.mapAttrs entry files
          )
        ))} $out
        fsck.erofs $out
      '';
    };

    assertions = [
      {
        assertion = lib.all (path: !lib.any (up: files ? ${up}) (parents path)) (
          lib.attrNames files
        );
        message = "etc: a file sits inside another";
      }
    ];
  };
}
