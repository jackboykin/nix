{
  workshop,
  lib,
  opt,
  ...
}: {
  options = {
    nixpkgs.config = opt lib.types.raw {};
    assertions = opt (lib.types.listOf lib.types.raw) [];
  };

  config._module.args.pkgs = import ../builders.nix {inherit lib workshop;};
}
