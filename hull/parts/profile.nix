{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  cfg = config.environment;
  environment = cfg.sessionVariables // {PATH = "/usr/bin";};
in {
  options = {
    environment = {
      systemPackages = opt (types.listOf types.package) [];
      sessionVariables = opt (types.attrsOf types.str) {};
      shells = opt (types.listOf (types.either types.shellPackage types.path)) [];
    };
  };

  config = {
    environment = {
      systemPackages = with pkgs; [
        acl
        attr
        bash
        bzip2
        coreutils
        cpio
        cryptsetup
        curl
        diffutils
        findutils
        gawk
        glibc-extra
        grep
        gzip
        kbd
        kmod
        less
        libcap
        man-db
        ncurses
        netcat
        patch
        procps
        sed
        systemd
        tar
        time
        tzdata
        util-linux
        whois
        which
        xz
        zstd
      ];

      sessionVariables = {
        LANG = "en_US.UTF-8";
        PAGER = "less";
        XDG_CONFIG_DIRS = "/etc/xdg:/usr/share/kde-etc/xdg";
      };
      etc = {
        profile.text = ''
          if [ -n "$PS1" ]; then
            PATH=/views/current/door:$PATH # what is typed here starts in the newest view
            PS1='\[\e[32m\]\w\[\e[0m\] \$ '
            alias ls='ls --color=auto'
          fi
        '';
        "pam/environment".text = lib.concatLines (
          lib.mapAttrsToList (name: value: "${name} DEFAULT=\"${value}\"") environment
        );
        shells.text = lib.concatLines (
          map (shell:
            if types.shellPackage.check shell
            then "/usr${shell.shellPath}"
            else "${shell}")
          cfg.shells
          ++ ["/usr/bin/bash" "/bin/sh"]
        );
        "locale.conf".text = "LANG=en_US.UTF-8\n";
      };
    };
  };
}
