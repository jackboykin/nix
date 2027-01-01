{
  config,
  lib,
  opt,
  pkgs,
  ...
}: {
  options.services.udev.extraRules = opt lib.types.lines "";

  config.environment.usr =
    {"lib/udev/rules.d/99-local.rules" = pkgs.writeText "99-local.rules" config.services.udev.extraRules;}
    // lib.genAttrs (
      map (name: "lib/udev/rules.d/${name}.rules") ["60-ltt2go-udev" "60-tpm-udev" "70-u2f"]
    ) (
      _: "/dev/null"
    );
}
