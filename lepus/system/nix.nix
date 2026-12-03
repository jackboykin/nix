{config, ...}: {
  nix = {
    settings.allowed-users = ["@admin"];
    optimise.automatic = true;
  };

  environment.variables.NH_FLAKE = "/Users/jack/nix";

  launchd.daemons.nix-prune = {
    path = [config.nix.package];
    script = ''
      nix-env -p /nix/var/nix/profiles/system --delete-generations +4
      nix-collect-garbage
    '';
    serviceConfig.StartCalendarInterval = [
      {
        Hour = 4;
        Minute = 0;
      }
    ];
  };
}
