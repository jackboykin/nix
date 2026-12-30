{
  config,
  inputs,
  lib,
  opt,
  ...
}: let
  inherit (lib) types;
  cfg = config.nixpkgs;
in {
  options = {
    nixpkgs = {
      hostPlatform = opt types.str "x86_64-linux";
      overlays = opt (types.listOf types.raw) [];
      config = opt (types.attrsOf types.raw) {};
    };
    assertions = opt (types.listOf types.raw) [];
    warnings = opt (types.listOf types.str) [];
  };

  config._module.args.pkgs = import inputs.nixpkgs {
    system = cfg.hostPlatform;
    inherit (cfg) config overlays;
  };
}
