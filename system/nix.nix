{config, ...}: {
  nix = {
    channel.enable = false;

    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
        "git-hashing"
      ];
      allowed-users = ["root"];
      flake-registry = "";
      use-xdg-base-directories = true;
      keep-outputs = true;
      max-jobs = 2;
    };
    extraOptions = "!include ${config.sops.secrets.octocat.path}";
  };

  sops.secrets.octocat.owner = "jack";

  nixpkgs.config.allowUnfree = true;

  environment.sessionVariables.NH_FLAKE = "${config.users.users.jack.home}/nix";
}
