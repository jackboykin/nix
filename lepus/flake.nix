{
  description = "Modular nix-darwin Configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };

    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-config = {
      url = "github:jackboykin/nixos-config";
      flake = false;
    };

    quarry = {
      url = "github:jackboykin/quarry";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs @ {
    nix-darwin,
    sops-nix,
    ...
  }: {
    darwinConfigurations.lepus = nix-darwin.lib.darwinSystem {
      modules = [
        ./system
        ./user
        (import ./system/homebrew.nix inputs)
        {
          nixpkgs.overlays = import ./overlays inputs;
          sops.defaultSopsFile = "${inputs.nixos-config}/secrets/secrets.yaml";
        }
        sops-nix.darwinModules.sops
      ];
    };
  };
}
