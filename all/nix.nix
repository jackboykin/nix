{
  config,
  inputs,
  ...
}: {
  nix = {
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

  environment = {
    sessionVariables.NIX_PATH = "nixpkgs=flake:nixpkgs";
    etc."nix/registry.json".text = builtins.toJSON {
      version = 2;
      flakes = [
        {
          exact = true;
          from = {
            id = "nixpkgs";
            type = "indirect";
          };
          to = {
            type = "path";
            path = "${inputs.nixpkgs}";
          };
        }
      ];
    };
  };

  sops = {
    secrets.octocat = {};
    templates.nix-access-tokens = {
      owner = "jack";
      content = "access-tokens = github.com=${config.sops.placeholder.octocat}\n";
    };
  };
}
