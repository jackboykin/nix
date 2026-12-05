{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (import ../theme.nix) colors;

  unbold =
    lib.genAttrs [
      "binary_printable"
      "glob"
      "semver"
      "semver-range"
      "shape_datetime"
      "shape_glob_interpolation"
      "shape_globpattern"
      "shape_internalcall"
      "shape_keyword"
      "shape_list"
      "shape_record"
      "shape_string_interpolation"
    ] (_: "cyan")
    // lib.genAttrs [
      "binary_whitespace"
      "closure"
      "header"
      "shape_closure"
      "shape_externalarg"
      "shape_signature"
    ] (_: "green")
    // lib.genAttrs [
      "binary_ascii_other"
      "shape_binary"
      "shape_float"
      "shape_int"
      "shape_pipe"
      "shape_redirection"
    ] (_: "purple")
    // lib.genAttrs ["shape_block" "shape_flag" "shape_table"] (_: "blue")
    // lib.genAttrs ["binary_non_ascii" "shape_range"] (_: "yellow");

  colorConfig =
    unbold
    // {
      row_index = colors.surface2;
      separator = colors.surface2;
      search_result = ''{fg: "${colors.background}", bg: "${colors.yellow}"}'';
      shape_external = colors.red;
      shape_external_resolved = colors.cyan;
      shape_garbage = colors.red;
    };

  toNu = v:
    if lib.hasPrefix "{" v
    then v
    else ''"${v}"'';

  aliases = {
    cf = ''claude --system-prompt=""'';
    cfw = ''claude --system-prompt="" --settings '{"disableWorkflows": false}' '';
    eza = "eza --icons auto --git";
    l = "eza --icons -la --no-user --no-time --no-permissions --git --group-directories-first";
    lr = "eza --icons -laR --git-ignore --git --no-user --no-time --no-permissions --group-directories-first";
    t = "eza --icons --tree --git-ignore";
  };

  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  inherit (config.users.users.jack) home;
  dir =
    if isDarwin
    then "Library/Application Support/nushell"
    else ".config/nushell";
  nh =
    if isDarwin
    then "nh darwin"
    else "nh os";
in {
  options.nushell = {
    path = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
    };

    env = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
    };

    autoloads = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [];
    };
  };

  config = {
    environment.shells = [pkgs.nushell];
    environment.systemPackages = [pkgs.nushell];

    castle.links = {
      "${dir}/autoload" = pkgs.symlinkJoin {
        name = "nushell-autoload";
        paths = map (p: "${p}/share/nushell/vendor/autoload") config.nushell.autoloads;
      };

      "${dir}/env.nu" = pkgs.writeText "env.nu" ''
        $env.PATH = ($env.PATH? | default [] | prepend ${builtins.toJSON (["${home}/.local/bin"] ++ config.nushell.path)} | uniq)
        ${lib.concatLines (lib.mapAttrsToList (k: v: "$env.${k} = ${builtins.toJSON v}") config.nushell.env)}
      '';

      "${dir}/config.nu" = pkgs.writeText "config.nu" ''
        $env.config.show_banner = false
        $env.config.history.file_format = "sqlite"
        $env.config.completions.algorithm = "fuzzy"
        $env.config.highlight_resolved_externals = true

        $env.config.color_config = ($env.config.color_config | merge {
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (k: v: "    ${k}: ${toNu v}") colorConfig)}
        })

        $env.PROMPT_COMMAND = {||
            let dir = if ($env.PWD | str starts-with $nu.home-dir) {
                $env.PWD | str replace $nu.home-dir "~"
            } else { $env.PWD }
            let branch = (try { jj log --ignore-working-copy --no-graph --color never -r 'heads(::@ & bookmarks())' -T 'local_bookmarks.join(" ")' err> /dev/null } catch { try { git --no-optional-locks symbolic-ref --quiet --short HEAD err> /dev/null } } | default "" | str trim)
            let git = if $branch == "" { "" } else { $" (ansi --escape {fg: "${colors.surface2}"})($branch)" }
            $"(ansi --escape {fg: "${colors.blue}"})($dir)($git)(ansi reset)"
        }
        $env.PROMPT_COMMAND_RIGHT = ""
        $env.PROMPT_INDICATOR = {||
            let color = if $env.LAST_EXIT_CODE == 0 { "${colors.magenta}" } else { "${colors.red}" }
            $" (ansi --escape {fg: ($color)})❯(ansi reset) "
        }

        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (k: v: ''alias "${k}" = ${lib.removeSuffix " " v}'') aliases
        )}
        def nf [] { nu ($env.NH_FLAKE | path join lint fmt.nu) }

        alias nr = ${nh} switch
        def nup [] {
            nu ($env.NH_FLAKE | path join overlays up.nu)
            let lock = open --raw ($env.NH_FLAKE | path join flake.lock) | from json
            let here = $lock.nodes.root.inputs | transpose name node | where {|i|
                let url = $lock.nodes | get $i.node | get original.url? | default ""
                not ($url | str starts-with "file://") or ($url | str substring 7.. | path exists)
            }
            nix flake update --flake $env.NH_FLAKE ...$here.name
        }
        def nru [] { nup; ${nh} switch }
      '';
    };
  };
}
