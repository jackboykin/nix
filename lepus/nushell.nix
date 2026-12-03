{
  config,
  lib,
  pkgs,
  ...
}: let
  dir = config.programs.nushell.configDir;

  path = [
    ''$"($env.HOME)/.local/bin"''
    ''$"/etc/profiles/per-user/($env.USER)/bin"''
    ''"/run/current-system/sw/bin"''
    ''"/nix/var/nix/profiles/default/bin"''
  ];

  variables = lib.filterAttrs (_: v: lib.isString v && !lib.hasInfix "$" v) config.environment.variables;
in {
  options.programs.nushell.autoloads = lib.mkOption {
    type = lib.types.listOf lib.types.package;
    default = [];
  };

  config = {
    environment.systemPackages = [pkgs.nushell];

    programs.nushell = {
      configDir = "Library/Application Support/nushell";
      autoloads = [
        (pkgs.writeTextDir "share/nushell/vendor/autoload/20-lepus.nu" ''
          alias nr = nh darwin switch
          alias np = sudo launchctl kickstart system/org.nixos.nix-prune
          def nru [] {
            nu ($env.NH_FLAKE | path join overlays up.nu)
            let lock = open --raw ($env.NH_FLAKE | path join flake.lock) | from json
            nix flake update --flake $env.NH_FLAKE ...($lock.nodes.root.inputs | columns | where $it != stel)
            nh darwin switch
          }
        '')
      ];
    };

    castle.links = {
      "${dir}/autoload" = pkgs.symlinkJoin {
        name = "nushell-autoload";
        paths = map (p: "${p}/share/nushell/vendor/autoload") config.programs.nushell.autoloads;
      };

      "${dir}/env.nu" = pkgs.writeText "env.nu" ''
        $env.PATH = ($env.PATH? | default [] | prepend [
        ${lib.concatMapStringsSep "\n" (p: "    ${p}") path}
        ] | uniq)
        ${lib.concatLines (lib.mapAttrsToList (k: v: "$env.${k} = ${builtins.toJSON v}") variables)}
      '';
    };
  };
}
