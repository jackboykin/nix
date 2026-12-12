{
  lib,
  pkgs,
  ...
}: let
  units = {
    inference = "rustingstrata";
    plasma = "plasma";
  };
  command = name: unit:
    pkgs.writeShellScriptBin name ''
      case "''${1:-}" in
        start | stop) exec systemctl "$1" ${unit} ;;
        *) echo "usage: ${name} start|stop" >&2 && exit 2 ;;
      esac
    '';
in {
  environment.systemPackages = lib.mapAttrsToList command units;

  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (subject.user == "jack" &&
          action.id == "org.freedesktop.systemd1.manage-units" &&
          ${builtins.toJSON (map (unit: "${unit}.service") (lib.attrValues units))}.indexOf(action.lookup("unit")) >= 0) return polkit.Result.YES;
    });
  '';
}
