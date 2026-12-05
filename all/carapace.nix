{
  lib,
  pkgs,
  ...
}: {
  users.users.jack.packages = [pkgs.carapace];

  nushell.autoload."30-carapace" = pkgs.runCommand "carapace.nu" {} ''
    ${lib.getExe pkgs.carapace} _carapace nushell \
      | sed 's|"/homeless-shelter|$"($env.HOME)|g' > $out
  '';
}
