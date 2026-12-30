{config, ...}: {
  nix = {
    channel.enable = false;
    optimise.automatic = true;
    settings.allowed-users = ["@admin"];
  };

  system = {
    systemBuilderCommands = "mkdir $out/fseventsd && touch $out/fseventsd/ignore";
    activationScripts.postActivation.text = "ln -sfn ${config.system.profile}/fseventsd /nix/.fseventsd";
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
