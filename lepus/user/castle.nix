{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (config.castle) links dirs;
  manifest = pkgs.writeText "castle-links" (lib.concatLines (lib.attrNames links));

  apply = pkgs.writeShellScript "castle" ''
    set -euo pipefail
    PATH=${lib.makeBinPath [pkgs.coreutils pkgs.gnugrep]}

    link() {
      local to=$HOME/$1
      if [ -e "$to" ] && [ ! -L "$to" ]; then
        echo "castle: $to is not a link, moving it to $to.castle-bak" >&2
        mv "$to" "$to.castle-bak"
      fi
      mkdir -p "$(dirname "$to")"
      ln -sfn "$2" "$to"
    }

    ${lib.concatLines (map (dir: "mkdir -pm 700 \"$HOME\"/${lib.escapeShellArg dir}") dirs)}
    ${lib.concatLines (lib.mapAttrsToList (path: src: "link ${lib.escapeShellArgs [path src]}") links)}

    state=$HOME/.local/state/castle/links
    if [ -f "$state" ]; then
      while IFS= read -r path; do
        if [ -L "$HOME/$path" ]; then
          rm "$HOME/$path"
          rmdir -p --ignore-fail-on-non-empty "$(dirname "$HOME/$path")"
        fi
      done < <(grep -vxFf ${manifest} "$state" || true)
    fi
    install -Dm644 ${manifest} "$state"
  '';
in {
  options.castle = {
    links = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = {};
    };

    dirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
    };
  };

  config.system.activationScripts.postActivation.text = ''
    /usr/bin/sudo -u ${config.system.primaryUser} -H ${apply}
  '';
}
