{
  config,
  pkgs,
  ...
}: {
  nushell = {
    path = ["/run/current-system/sw/bin"];
    env = config.environment.sessionVariables;

    autoload."20-lepus" = pkgs.writeText "lepus.nu" ''
      alias winnow = sudo launchctl kickstart system/scri.winnow
    '';
  };
}
