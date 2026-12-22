{
  config,
  lib,
  ...
}: let
  apps = "${config.system.build.applications}/Applications";
  user = config.system.primaryUser;
  owner = "${user}:admin";
  lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister";
in {
  system.activationScripts.applications.text = lib.mkForce ''
    echo "setting up /Applications..." >&2

    place() {
      local src=$1 dst=/Applications/''${1##*/}
      local new=/Applications/.''${1##*/}.new old=/Applications/.''${1##*/}.old
      [ "$(xattr -p org.nixos.app "$dst" 2>/dev/null)" = "$src" ] && return
      rm -rf "$new" "$old"
      if ditto "$src" "$new" && chmod -R u+w "$new" && chown -R ${owner} "$new" \
        && xattr -w org.nixos.app "$src" "$new" \
        && { [ ! -e "$dst" ] || mv "$dst" "$old"; } && mv "$new" "$dst"; then
        rm -rf "$old"
        sudo -u ${user} ${lsregister} -f "$dst"
        echo "placed $dst" >&2
      else
        [ -e "$dst" ] || [ ! -e "$old" ] || mv "$old" "$dst"
        rm -rf "$new"
        echo "warning: could not place $dst; does this terminal have App Management?" >&2
      fi
    }

    for src in ${apps}/*.app; do
      if [ -e "$src" ]; then place "$src"; fi
    done

    for app in /Applications/*.app; do
      if xattr -p org.nixos.app "$app" &>/dev/null && [ ! -e "${apps}/''${app##*/}" ]; then
        rm -rf "$app" && echo "removed $app" >&2 || echo "warning: could not remove $app" >&2
      fi
    done
  '';
}
