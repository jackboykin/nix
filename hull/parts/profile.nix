{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  cfg = config.environment;
  packages = opt (types.listOf types.package) [];
  strings = opt (types.listOf types.str) [];
  variables = opt (types.attrsOf (types.either types.str (types.listOf types.str))) {};

  relative = lib.mapAttrs (
    _: suffixes: lib.concatMap (profile: map (suffix: profile + suffix) suffixes) cfg.profiles
  );
  join = lib.zipAttrsWith (_: lists: lib.concatStringsSep ":" (lib.concatMap lib.toList lists));
  session = join [cfg.sessionVariables (relative cfg.profileRelativeSessionVariables)];
  path = {PATH = "/run/wrappers/bin:${session.PATH}";};

  exports = pkgs.writeText "set-environment" ''
    export __NIXOS_SET_ENVIRONMENT_DONE=1
    ${lib.concatLines (
      lib.mapAttrsToList (name: value: "export ${name}=\"${value}\"") (
        join [cfg.variables] // session // path
      )
    )}
    ${cfg.extraInit}
  '';
in {
  options = {
    environment = {
      inherit variables;
      systemPackages = packages;
      sessionVariables = variables;
      profileRelativeSessionVariables = opt (types.attrsOf (types.listOf types.str)) {};
      profiles = strings;
      pathsToLink = strings;
      extraInit = opt types.lines "";
      extraSetup = opt types.lines "";
      shells = opt (types.listOf (types.either types.shellPackage types.path)) [];
    };
    system = {
      path = lib.mkOption {type = types.package;};
      daemons = packages;
      fsPackages = packages;
    };
  };

  config = {
    systemd.packages = config.system.daemons;
    services.udev.packages = config.system.daemons;

    system.path = pkgs.buildEnv {
      name = "system-path";
      paths = lib.unique cfg.systemPackages;
      inherit (cfg) pathsToLink;
      ignoreCollisions = true;
      postBuild = ''
        find $out/bin -maxdepth 1 -name ".*-wrapped*" -type l -delete
        if [ -w $out/share/glib-2.0/schemas ]; then
          ${pkgs.glib.dev}/bin/glib-compile-schemas $out/share/glib-2.0/schemas
        fi
        ${cfg.extraSetup}
      '';
    };

    environment = {
      systemPackages =
        config.system.daemons
        ++ config.system.fsPackages
        ++ map (package: lib.setPrio ((package.meta.priority or lib.meta.defaultPriority) + 3) package) (with pkgs; [
          acl
          attr
          bashInteractive
          bzip2
          coreutils-full
          cpio
          cryptsetup
          curl
          diffutils
          findutils
          gawk
          getconf
          getent
          glibc.bin
          gnugrep
          gnupatch
          gnused
          gnutar
          gzip
          kbd
          kmod
          less
          libcap
          man-db
          mkpasswd
          ncurses
          netcat
          procps
          systemd
          time
          util-linux
          which
          xz
          zstd
        ])
        ++ [config.system.locales];

      profiles = lib.mkDefault ["/etc/profiles/per-user/$USER" "/run/current-system/sw"];
      profileRelativeSessionVariables = {
        PATH = ["/bin"];
        INFOPATH = ["/share/info"];
        LIBEXEC_PATH = ["/libexec"];
        TERMINFO_DIRS = ["/share/terminfo"];
        XDG_CONFIG_DIRS = ["/etc/xdg"];
        XDG_DATA_DIRS = ["/share"];
      };
      sessionVariables = {
        TZDIR = "/etc/zoneinfo";
        XDG_CONFIG_DIRS = lib.mkAfter ["/etc/xdg"];
      };
      variables = {
        LANG = "en_US.UTF-8";
        LOCALE_ARCHIVE = "/run/current-system/sw/lib/locale/locale-archive";
        PAGER = "less";
      };
      pathsToLink = [
        "/bin"
        "/etc/dbus-1"
        "/etc/xdg"
        "/lib"
        "/libexec"
        "/sbin"
        "/share"
      ];

      etc = {
        profile.text = ''
          [ -n "$__NIXOS_SET_ENVIRONMENT_DONE" ] || . ${exports}
          [ -z "$BASH_VERSION" ] || . /etc/bashrc
        '';
        bashrc.text = ''
          [ -n "$__NIXOS_SET_ENVIRONMENT_DONE" ] || . ${exports}
          if [ -n "$PS1" ]; then
            PS1='\[\e[32m\]\w\[\e[0m\] \$ '
            alias ls='ls --color=auto'
          fi
        '';
        "pam/environment".text = lib.concatLines (lib.mapAttrsToList (name: value: ''
            ${name} DEFAULT="${lib.replaceStrings ["$HOME" "$USER"] ["@{HOME}" "@{PAM_USER}"] value}"'')
          (session // path));
        "environment.d/50-path.conf".text = "PATH=\"${path.PATH}\"\n";
        shells.text = lib.concatLines (
          map (shell:
            if types.shellPackage.check shell
            then "/run/current-system/sw${shell.shellPath}"
            else "${shell}")
          cfg.shells
          ++ ["/run/current-system/sw/bin/bash" "/bin/sh"]
        );
        "locale.conf".text = "LANG=en_US.UTF-8\n";
        "man_db.conf".text = "MANPATH_MAP /run/current-system/sw/bin /run/current-system/sw/share/man\n";
        zoneinfo.source = "${pkgs.tzdata}/share/zoneinfo";
      };
    };
  };
}
