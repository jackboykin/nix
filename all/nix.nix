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
    extraOptions = "!include ${config.sops.templates.nix-access-tokens.path}";
  };

  sops = {
    secrets.octocat = {};
    templates.nix-access-tokens = {
      owner = "jack";
      content = "access-tokens = github.com=${config.sops.placeholder.octocat}\n";
    };
  };

  nixpkgs.config.allowUnfree = true;

  environment.sessionVariables = {
    NH_FILE = "${config.users.users.jack.home}/nix";
    NH_ATTRP = config.networking.hostName;
  };
}
