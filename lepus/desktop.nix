{pkgs, ...}: let
  prune = pkgs.writeShellScript "defaults-prune" ''
    keys() {
      sed -nE "s/^(.*)defaults write ('[^']*'|[^ ']+) ('[^']*'|[^ ']+) .*/\1defaults delete \2 \3/p" "$1" | sort -u
    }
    while IFS= read -r cmd; do
      echo >&2 "$cmd"
      eval "$cmd" || true
      [[ $cmd == *com.apple.dock* ]] && dock=1
    done < <(comm -23 <(keys "$1") <(keys "$2"))
    [[ -z ''${dock-} ]] || killall Dock || true
  '';
in {
  system.activationScripts.preActivation.text = ''
    [ -e /run/current-system/activate ] && ${prune} /run/current-system/activate "$systemConfig/activate"
  '';

  system.defaults = {
    NSGlobalDomain.NSWindowShouldDragOnGesture = true;
    finder.AppleShowAllFiles = true;
    dock = {
      autohide = true;
      autohide-delay = 0.0;
      autohide-time-modifier = 0.25;
    };
  };
}
