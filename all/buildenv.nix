{
  lib,
  pkgs,
  ...
}: let
  source = pkgs.path + "/pkgs/build-support/buildenv/builder.pl";
  builder = src: "${pkgs.replaceVars src {inherit (builtins) storeDir;}}";
  swap = builtins.replaceStrings [(builder source)] [
    (builder (
      pkgs.runCommand "builder.pl" {} "patch -o $out ${source} ${../patches/buildenv.patch}"
    ))
  ];
in {
  options.system.path = lib.mkOption {
    apply = path:
      if swap path.buildCommand != path.buildCommand
      then path.overrideAttrs (old: {buildCommand = swap old.buildCommand;})
      else lib.warn "buildenv.nix: system.path no longer runs nixpkgs' builder.pl, drop the patch" path;
  };
}
