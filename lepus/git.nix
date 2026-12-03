{
  config,
  lib,
  pkgs,
  ...
}: {
  options.programs.git = {
    enable = lib.mkEnableOption "git";
    config = lib.mkOption {
      type = lib.types.attrsOf lib.types.attrs;
    };
  };

  config = {
    users.users.jack.packages = [pkgs.git];

    castle.links.".config/git/config" = pkgs.writeText "gitconfig" (
      lib.generators.toGitINI config.programs.git.config
    );
  };
}
