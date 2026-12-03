{config, ...}: {
  nix = {
    settings.allowed-users = ["@admin"];
    optimise.automatic = true;
  };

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
