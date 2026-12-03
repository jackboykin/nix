{config, ...}: {
  nix = {
    channel.enable = false;

    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
        "git-hashing"
      ];
      allowed-users = [
        "root"
        "@admin"
      ];
      flake-registry = "";
      use-xdg-base-directories = true;
      keep-outputs = true;
      max-jobs = 2;
    };

    optimise.automatic = true;
    extraOptions = "!include ${config.sops.secrets.octocat.path}";
  };

  sops.secrets.octocat.owner = "jack";

  nixpkgs.config.allowUnfree = true;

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
