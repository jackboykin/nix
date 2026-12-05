{
  description = "Modular NixOS and nix-darwin Configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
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

    bcachefs = {
      url = "github:koverstreet/bcachefs-tools/11c35f7035c6becab6132aaeb0d829ade1ce0101";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        rust-overlay.follows = "rust-overlay";
        crane.follows = "lanzaboote/crane";
        flake-compat.follows = "";
        nix-github-actions.follows = "";
        charon.follows = "";
      };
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
    nixpkgs,
    nix-darwin,
    sops-nix,
    ...
  }: let
    inherit (nixpkgs) lib;

    build = {
      nixos = lib.nixosSystem;
      darwin = nix-darwin.lib.darwinSystem;
    };

    modules = dir:
      map (name: dir + "/${name}")
      (lib.filter (lib.hasSuffix ".nix") (lib.attrNames (builtins.readDir dir)));

    configurations = class:
      lib.mapAttrs (name: _:
        build.${class} {
          specialArgs = {inherit inputs;};
          modules =
            modules ./all
            ++ modules ./${name}
            ++ [
              sops-nix."${class}Modules".sops
              {nixpkgs.overlays = import ./overlays inputs;}
            ];
        })
      (lib.filterAttrs (_: host: host.class or null == class) (import ./hosts.nix));
  in {
    nixosConfigurations = configurations "nixos";
    darwinConfigurations = configurations "darwin";
  };
}
