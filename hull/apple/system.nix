# The system is a directory, and this is how one goes over to it. `start` is what each start of the machine needs as well,
# as nothing in /run outlives one
{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  inherit (config.system) build primaryUser;
  inherit (config.networking) hostName;
  cfg = config.system;
  user = config.users.users.${primaryUser};
  shell = "/run/current-system/sw${user.shell.shellPath}";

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
    };
  };
  steps = opt types.lines "";
in {
  options = {
    networking.hostName = lib.mkOption {type = types.str;};
    environment.etc = opt (types.attrsOf (types.submodule file)) {};
    system = {
      start = steps;
      activate = steps;
      content = opt (types.attrsOf types.path) {};
    };
  };

  config = {
    launchd.daemons.start.command = ["/nix/var/nix/profiles/system/start"];

    system = {
      content = {
        inherit (build) sw;
        etc = pkgs.linkFarm "etc" (lib.mapAttrs (_: file: file.source) config.environment.etc);
        start = pkgs.writeShellScript "start" ''
          set -eu
          ln -sfn "$(readlink -f /nix/var/nix/profiles/system)" /run/current-system # first, as one's shell is in there
          ${cfg.start}
        '';
        activate = pkgs.writeShellScript "activate" ''
          set -euo pipefail
          export PATH=/usr/bin:/bin:/usr/sbin:/sbin
          [ "$(id -u)" = 0 ] || { echo "only root can do this" >&2; exit 1; }
          umask 022; cd /
          new=$(dirname "$0"); new=$(readlink -f "$new"); old=$(readlink -f /run/current-system || true)
          say() { echo "$*" >&2; }
          # as who sits here, in their session
          as_user() { launchctl asuser ${toString user.uid} sudo -u ${primaryUser} -H -- "$@"; }

          # ---- /etc: a link to each file there is, by way of one that changes all of them at once
          ln -sfn "$(readlink -f "$new/etc")" /etc/static
          (cd /etc/static/; find . -type l) | while read -r file; do
            file=''${file#./}
            [ "$(readlink "/etc/$file" || true)" != "/etc/static/$file" ] || continue
            mkdir -p "$(dirname "/etc/$file")"
            [ ! -e "/etc/$file" ] || mv "/etc/$file" "/etc/$file.before"
            ln -sfn "/etc/static/$file" "/etc/$file"
          done
          { find /etc/ -type l 2>/dev/null || true; } | while read -r file; do
            case $(readlink "$file") in /etc/static/*) [ -e "$file" ] || { rm "$file"; [ ! -e "$file.before" ] || mv "$file.before" "$file"; } ;; esac
          done

          for name in ComputerName HostName LocalHostName; do
            [ "$(scutil --get $name 2>/dev/null)" = ${hostName} ] || scutil --set $name ${hostName}
          done
          [ "$(dscl . -read /Users/${primaryUser} UserShell)" = "UserShell: ${shell}" ] || dscl . -create /Users/${primaryUser} UserShell ${shell}

          "$new/start" || say "start did not get to its end: see above"
          ${cfg.activate}
          ln -sfn "$new" /run/current-system
          ln -sfn /run/current-system /nix/var/nix/gcroots/current-system
        '';
      };
      build.toplevel = pkgs.linkFarm "system-${hostName}" cfg.content;
    };
  };
}
