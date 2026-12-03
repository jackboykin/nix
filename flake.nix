{
  description = "Modular NixOS and nix-darwin Configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";

    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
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

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        rust-overlay.follows = "rust-overlay";
        pre-commit.follows = "";
      };
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ffmpeg = {
      url = "git+https://git.ffmpeg.org/ffmpeg.git?shallow=1";
      flake = false;
    };

    ago = {
      url = "github:jackboykin/ago";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    quarry = {
      url = "github:jackboykin/quarry";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    laminix = {
      url = "github:jackboykin/laminix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    run0-tty = {
      url = "github:jackboykin/run0-tty";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";
      flake = false;
    };

    stel = {
      url = "git+file:///home/jack/Projects/stel?ref=master";
      flake = false;
    };
  };

  outputs = inputs @ {
    self,
    nixpkgs,
    nix-darwin,
    lanzaboote,
    sops-nix,
    laminix,
    ...
  }: let
    inherit (nixpkgs) lib;

    darwin = [
      "nixpkgs-darwin"
      "nix-darwin"
      "nix-homebrew"
      "homebrew-core"
      "homebrew-cask"
    ];

    inputSources = let
      node = i: {
        key = i.outPath;
        children = lib.attrValues (removeAttrs (i.inputs or {}) darwin);
      };
    in
      lib.remove self.outPath (map (n: n.key) (builtins.genericClosure {
        startSet = [(node self)];
        operator = n: map node n.children;
      }));

    overlays = import ./overlays inputs;
  in {
    nixosConfigurations.nixos-orion = lib.nixosSystem {
      modules = [
        "${inputs.stel}/scripts/vfio-lend.nix"
        "${inputs.stel}/hosts/linux/session.nix"
        ./system
        ./user
        ./orion
        {
          nixpkgs.overlays = overlays;
          system.extraDependencies = inputSources;
        }
        lanzaboote.nixosModules.lanzaboote
        sops-nix.nixosModules.sops
        laminix.nixosModules.default
      ];
    };

    darwinConfigurations.lepus = nix-darwin.lib.darwinSystem {
      modules = [
        ./lepus/system
        ./lepus/user
        (import ./lepus/system/homebrew.nix inputs)
        {
          nixpkgs.overlays = import ./lepus/overlays inputs;
          sops.defaultSopsFile = ./secrets/secrets.yaml;
        }
        sops-nix.darwinModules.sops
      ];
    };
  };
}
