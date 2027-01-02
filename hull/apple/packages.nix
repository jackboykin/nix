{
  config,
  lib,
  opt,
  pkgs,
  workshop,
  ...
}: let
  inherit (lib) types;
  cfg = config.environment;
  # what Apple has already is given, and nothing to install
  packages = opt (types.listOf types.raw) [];
  user = {name, ...}: {
    options = {
      inherit packages;
      uid = lib.mkOption {type = types.int;};
      home = opt types.str "/Users/${name}";
      shell = lib.mkOption {type = types.shellPackage;};
    };
  };
in {
  options = {
    assertions = opt (types.listOf types.raw) [];
    nixpkgs.config = opt types.raw {};
    users.users = opt (types.attrsOf (types.submodule user)) {};
    environment = {
      systemPackages = packages;
      sessionVariables = opt (types.attrsOf types.str) {};
      shells = opt (types.listOf types.shellPackage) [];
    };
    system = {
      primaryUser = lib.mkOption {type = types.str;};
      build = opt (types.lazyAttrsOf types.raw) {};
    };
  };

  config = {
    _module.args.pkgs = import ../../apple/builders.nix {inherit lib workshop;};

    environment.etc.shells.text = lib.concatLines (
      ["/bin/bash" "/bin/sh" "/bin/zsh"] ++ map (shell: "/run/current-system/sw${shell.shellPath}") cfg.shells
    );

    # one tree of all that is asked for. Two that give one name and disagree are an error
    system.build.sw = pkgs.runCommand "sw" {} ''
      for package in ${toString (lib.unique (map (package: "${package}") (lib.filter (package: !(package ? given)) (
        cfg.systemPackages ++ lib.concatMap (user: user.packages) (lib.attrValues config.users.users)
      ))))}; do
        cd $package
        find -L bin share -type f 2>/dev/null | while read -r file; do
          if [ -e "$out/$file" ]; then
            cmp -s "$file" "$out/$file" || echo "$file: $package, and $(readlink "$out/$file")" >>$TMPDIR/twice
          else
            mkdir -p "$out/$(dirname "$file")"; ln -s "$package/$file" "$out/$file"
          fi
        done
        for app in Applications/*.app; do [ ! -e "$app" ] || { mkdir -p $out/Applications; ln -s "$package/$app" $out/Applications/; }; done
      done
      if [ -e $TMPDIR/twice ]; then cat $TMPDIR/twice; exit 1; fi
    '';
  };
}
