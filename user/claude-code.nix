{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (config.users.users.jack) home;
  json = pkgs.formats.json {};

  marketplace = pkgs.runCommand "claude-plugins" {} ''
    mkdir -p $out/.claude-plugin
    cp ${json.generate "marketplace.json" {
      name = "nix";
      owner.name = "jack";
      plugins = map (name: {
        inherit name;
        source = "./${name}";
      }) (lib.attrNames config.claude.plugins);
    }} $out/.claude-plugin/marketplace.json
    ${lib.concatLines (lib.mapAttrsToList (name: src: "cp -r ${src} $out/${name}") config.claude.plugins)}
  '';
in {
  options.claude = {
    plugins = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = {};
    };

    memory = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
    };
  };

  config = {
    users.users.jack.packages = [pkgs.claude-code];

    # settings.json lives in the grimoire and names this path
    castle.links =
      {".claude/marketplace" = marketplace;}
      // lib.mapAttrs' (repo: checkout:
        lib.nameValuePair
        ".claude/projects/${lib.replaceStrings ["/"] ["-"] "${home}/${checkout}"}/memory"
        "${home}/core/grimoire/${repo}")
      config.claude.memory;

    claude.memory.nix = "nix";

    claude.plugins = {
      ago = "${pkgs.ago-src}/plugin";
      quarry = "${pkgs.quarry-src}/plugin";
    };
  };
}
