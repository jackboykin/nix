{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  cfg = config.services.udev;
  tools = pkgs.buildEnv {
    name = "udev-path";
    paths = with pkgs; [coreutils gnused gnugrep util-linux systemd];
    pathsToLink = ["/bin"];
    ignoreCollisions = true;
  };

  build = {
    name,
    path,
    packages,
  }:
    pkgs.runCommand name {nativeBuildInputs = [pkgs.systemd];} ''
      mkdir $out
      echo 'ENV{PATH}="${path}"' > $out/00-path.rules
      for package in ${toString (lib.unique (map toString packages))}; do
        for rules in "$package"/{etc,lib}/udev/rules.d/*.rules; do
          [ ! -e "$rules" ] || cat "$rules" > "$out/$(basename "$rules")"
        done
      done
      substituteInPlace $out/*.rules \
        --replace-quiet '"/sbin/modprobe ' '"${pkgs.kmod}/bin/modprobe ' \
        --replace-quiet '"/sbin/blkid ' '"${pkgs.util-linux}/bin/blkid ' \
        --replace-quiet '"/bin/mount ' '"${pkgs.util-linux}/bin/mount '
      grep -hv '^[[:space:]]*#' $out/* | grep -oE '(IMPORT\{program\}=|RUN(\{program\})?\+?=)"[^" $]+' | sed 's/.*"//' | sort -u \
        | while read -r program; do
          case $program in
            /run/current-system/systemd/*) ;;
            /*) [ -x "$program" ] || { echo "udev: $program is missing" >&2; exit 1; } ;;
            *) [ -x "${pkgs.systemd}/lib/udev/$program" ] || { echo "udev: $program is missing" >&2; exit 1; } ;;
          esac
        done
      udevadm verify --resolve-names=late --no-style $out
    '';
in {
  options.services.udev = {
    packages = opt (types.listOf types.package) [];
    extraRules = opt types.lines "";
    build = lib.mkOption {type = types.raw;};
  };

  config = {
    services.udev = {
      inherit build;
      packages = [
        pkgs.systemd
        (pkgs.writeTextDir "lib/udev/rules.d/99-local.rules" cfg.extraRules)
      ];
    };

    environment.etc = {
      "udev/rules.d".source = build {
        name = "udev-rules";
        path = "${tools}/bin";
        inherit (cfg) packages;
      };
      "udev/hwdb.bin".source = pkgs.runCommand "hwdb.bin" {nativeBuildInputs = [pkgs.systemd];} ''
        mkdir -p etc/udev/hwdb.d
        for package in ${toString (lib.unique (map toString cfg.packages))}; do
          for hwdb in "$package"/{etc,lib}/udev/hwdb.d/*.hwdb; do
            [ ! -e "$hwdb" ] || cp "$hwdb" etc/udev/hwdb.d
          done
        done
        systemd-hwdb --root=$PWD --strict update
        mv etc/udev/hwdb.bin $out
      '';
    };
  };
}
