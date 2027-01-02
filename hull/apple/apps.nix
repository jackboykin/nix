# Programs with windows. Those built here are copied to /Applications, as macOS wants nothing from a link. The others update
# themselves, so a version would say nothing of them: one that is not there is fetched from its makers, and has to be signed
# by them
{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  inherit (config.system) primaryUser;
  cfg = config.apps;
  app.options = {
    team = lib.mkOption {
      type = types.str;
      description = "who signs it, as Apple knows them";
    };
    url = opt types.str "";
    cask = opt types.str ""; # or the name by which Homebrew knows where it is
  };
  lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister";
in {
  options.apps = {
    signed = opt (types.attrsOf (types.submodule app)) {};
    store = opt (types.attrsOf types.int) {};
  };

  config.system.activate = lib.mkAfter ''
    # ---- those built here
    place() {
      src=$1; name=$(basename "$1"); dst=/Applications/$name
      [ "$(xattr -p scri.app "$dst" 2>/dev/null)" != "$src" ] || return 0
      rm -rf "/Applications/.$name.new"
      if ditto "$src" "/Applications/.$name.new" && chmod -R u+w "/Applications/.$name.new" && chown -R ${primaryUser}:admin "/Applications/.$name.new" && xattr -w scri.app "$src" "/Applications/.$name.new"; then
        rm -rf "$dst" && mv "/Applications/.$name.new" "$dst" && as_user ${lsregister} -f "$dst" && say "$name is placed"
      else
        rm -rf "/Applications/.$name.new"; say "$name could not be placed. Does this terminal have App Management?"
      fi
    }
    for src in "$new"/sw/Applications/*.app; do [ ! -e "$src" ] || place "$(readlink -f "$src")" || say "$src is not where it should be"; done
    for dst in /Applications/*.app; do
      ! xattr -p scri.app "$dst" >/dev/null 2>&1 || [ -e "$new/sw/Applications/$(basename "$dst")" ] || { rm -rf "$dst" && say "$(basename "$dst") is gone" || say "$dst could not be removed"; }
    done

    # ---- those of others: NAME TEAM URL
    fetch() (
      set -e
      at=$(mktemp -d); trap 'hdiutil detach -quiet "$at/disk" 2>/dev/null || true; rm -rf "$at"' EXIT
      say "$1 is not here, and is fetched from $3"
      curl -fsSL -o "$at/it" "$3"
      case $(head -c 4 "$at/it") in
        xar!) # a package has its own way to install it
          pkgutil --check-signature "$at/it" | grep -q "($2)"
          mv "$at/it" "$at/it.pkg"; installer -pkg "$at/it.pkg" -target / >/dev/null ;;
        *)
          mkdir "$at/disk"; hdiutil attach -quiet -nobrowse -readonly -mountpoint "$at/disk" "$at/it"
          codesign --verify --deep --strict -R "anchor apple generic and certificate leaf[subject.OU] = \"$2\"" "$at/disk/$1.app"
          ditto "$at/disk/$1.app" "/Applications/$1.app"; chown -R ${primaryUser}:admin "/Applications/$1.app" ;;
      esac
    )
    ${lib.concatLines (lib.mapAttrsToList (name: app: ''
        [ -e ${lib.escapeShellArg "/Applications/${name}.app"} ] || fetch ${lib.escapeShellArg name} ${app.team} "${
          if app.url != ""
          then app.url
          else "$(curl -fsSL https://formulae.brew.sh/api/cask/${app.cask}.json | ${lib.getExe pkgs.jq} -r .url)"
        }" || say ${lib.escapeShellArg "${name} could not be had"}'')
      cfg.signed)}
    ${lib.concatLines (lib.mapAttrsToList (name: id: ''
        [ -e ${lib.escapeShellArg "/Applications/${name}.app"} ] || as_user ${lib.getExe pkgs.mas} install ${toString id} || say "${name} could not be had: is someone signed in to the App Store?"'')
      cfg.store)}
  '';
}
