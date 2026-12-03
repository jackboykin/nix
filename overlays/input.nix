# github.com/jackboykin/quarry/blob/master/flake.nix; drop once the overlays there and in ago build from final
input: name: final: _: let
  inherit (final.stdenv.hostPlatform) system;
  outputs = (import "${input}/flake.nix").outputs {
    self = input;
    nixpkgs = {
      inherit (final) lib;
      legacyPackages.${system} = final;
    };
  };
in {
  ${name} = outputs.packages.${system}.default;
}
