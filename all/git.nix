{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (import ../theme.nix) colors;

  msmtp = lib.getExe pkgs.msmtp;
  toml = pkgs.formats.toml {};

  settings = {
    user = {
      name = "Jack Boykin";
      email = "jtboykin.jb@gmail.com";
      signingKey = "key::ecdsa-sha2-nistp384 AAAAE2VjZHNhLXNoYTItbmlzdHAzODQAAAAIbmlzdHAzODQAAABhBCc5g0YlQLe5qhE7D8g4frRp/FKvPEa5GZNc51Zg4ZumOc53HPmCscAs6UVZwlNtpEoMC/HHBy/U69PU6ySlezD9rZx5bELcQkFOUU/phIegRexWtoqjX06Dl96UoUtiMA==";
    };
    init.defaultBranch = "master";
    pull.rebase = true;
    push.autoSetupRemote = true;
    rerere.enabled = true;
    commit.verbose = true;
    tag.gpgSign = true;
    merge.conflictStyle = "zdiff3";
    diff.algorithm = "histogram";
    diff.colorMoved = "default";
    alias.octo = ''!git -c credential.helper= -c "credential.helper=!gh auth git-credential" -c url.https://github.com/.insteadOf=git@github.com:'';

    sendemail = {
      sendmailCmd = msmtp;
      confirm = "always";
      annotate = true;
    };

    gpg = {
      format = "ssh";
      ssh.program = lib.getExe' pkgs.openssh "ssh-keygen";
    };

    pager.diff = "${lib.getExe pkgs.hunk} pager";
    color.diff = {
      new = colors.gitAdded;
      old = colors.gitDeleted;
    };
  };
in {
  users.users.jack.packages = [pkgs.git pkgs.b4 pkgs.msmtp pkgs.jujutsu];

  castle.links = {
    ".config/git/config" = pkgs.writeText "gitconfig" (lib.generators.toGitINI settings);

    ".config/jj/config.toml" = toml.generate "config.toml" {
      user = {inherit (settings.user) name email;};
      ui = {
        diff-formatter = ":git";
        pager = [(lib.getExe pkgs.hunk) "pager"];
      };
    };

    ".config/msmtp/config" = config.sops.templates.msmtp.path;
    ".config/gh/hosts.yml" = config.sops.templates.gh-hosts.path;
  };

  sops = {
    secrets = {
      fastmail = {};
      fastmail-smtp = {};
    };
    templates.gh-hosts = {
      owner = "jack";
      content = builtins.toJSON {
        "github.com" = {
          user = "jackboykin";
          users.jackboykin = null;
          oauth_token = config.sops.placeholder.octocat;
          git_protocol = "ssh";
        };
      };
    };
    templates.msmtp = {
      owner = "jack";
      content = ''
        account fastmail
        host smtp.fastmail.com
        tls on
        tls_starttls off
        auth on
        from ${config.sops.placeholder.fastmail}
        user ${config.sops.placeholder.fastmail}
        password ${config.sops.placeholder.fastmail-smtp}
      '';
    };
  };
}
