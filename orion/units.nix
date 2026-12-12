{pkgs, ...}: let
  units = [
    "inference"
    "plasma"
  ];
  command = unit:
    pkgs.writeShellScriptBin unit ''
      case "''${1:-}" in
        start | stop) exec systemctl "$1" ${unit} ;;
        *) echo "usage: ${unit} start|stop" >&2 && exit 2 ;;
      esac
    '';
in {
  environment.systemPackages = map command units;

  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (subject.user == "jack" &&
          action.id == "org.freedesktop.systemd1.manage-units" &&
          ${builtins.toJSON (map (unit: "${unit}.service") units)}.indexOf(action.lookup("unit")) >= 0) return polkit.Result.YES;
    });
  '';
}
