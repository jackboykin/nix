{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  linux = name: "${pkgs.linux-pam}/lib/security/pam_${name}.so";

  check = {
    auth = ["required ${linux "unix"}"];
    account = ["required ${linux "unix"}"];
  };
  session = lines:
    check
    // {
      session =
        [
          "required ${linux "env"} conffile=/etc/pam/environment readenv=0"
          "required ${linux "loginuid"}"
        ]
        ++ lines;
    };
  seat = session ["optional ${pkgs.systemd}/lib/security/pam_systemd.so"];
  deny = lib.genAttrs ["auth" "account" "password" "session"] (
    _: ["required ${linux "warn"}" "required ${linux "deny"}"]
  );
  text = stack:
    lib.concatLines (
      lib.concatLists (lib.mapAttrsToList (type: map (line: "${type} ${line}")) stack)
    );

  wrapper = source:
    pkgs.pkgsStatic.callPackage "${pkgs.path}/nixos/modules/security/wrappers/wrapper.nix" {
      sourceProg = source;
      unsecvars = pkgs.runCommand "unsecvars" {} ''
        mkdir $out
        tar xf ${pkgs.glibc.src} --strip-components=3 -C $out --wildcards '*/sysdeps/generic/unsecvars.h'
      '';
    };
  wrap = name: wrap: ''
    cp ${wrapper wrap.source}/bin/security-wrapper ${name}
    chmod 0000 ${name}
    chown ${wrap.owner}:${wrap.group} ${name}
    ${
      if wrap.capabilities == ""
      then "chmod u+s,${wrap.permissions} ${name}"
      else ''
        ${pkgs.libcap}/bin/setcap cap_setpcap,${wrap.capabilities} ${name}
        chmod ${wrap.permissions} ${name}''
    }
  '';
  root = source: {inherit source;};
in {
  options.security = {
    pam = opt (types.attrsOf (types.attrsOf (types.listOf types.str))) {};
    polkit = opt types.lines "";
    wrappers = opt (types.attrsOf (types.submodule {
      options = {
        source = lib.mkOption {type = types.path;};
        owner = opt types.str "root";
        group = opt types.str "root";
        permissions = opt types.str "u+rx,g+x,o+x";
        capabilities = opt types.str "";
      };
    })) {};
  };

  config = {
    security = {
      pam = {
        login = seat;
        systemd-user = seat;
        systemd-run0 = session [];
        kde = check;
        physlock = check;
        polkit-1 = check;
        other = deny;
      };
      wrappers = {
        unix_chkpwd = root "${pkgs.linux-pam}/bin/unix_chkpwd";
        mount = root "${lib.getBin pkgs.util-linux}/bin/mount";
        umount = root "${lib.getBin pkgs.util-linux}/bin/umount";
        fusermount3 = root "${pkgs.fuse3}/bin/fusermount3";
      };
    };

    environment.etc =
      lib.mapAttrs' (name: stack: lib.nameValuePair "pam.d/${name}" {text = text stack;}) config.security.pam
      // {
        "polkit-1/rules.d/10-hull.rules".text = ''
          polkit.addAdminRule(function(action, subject) { return ["unix-group:wheel"]; });
          ${config.security.polkit}
        '';
        "dbus-1".source = pkgs.makeDBusConf.override {
          suidHelper = "/bin/false";
          serviceDirectories = [config.system.path];
        };
      };

    system.daemons = [pkgs.polkit.out pkgs.dbus-broker pkgs.dbus];
    environment.systemPackages = [pkgs.polkit.bin];
    users.users = {
      messagebus.home = "/run/dbus";
      polkituser = {};
    };

    systemd = {
      services = {
        dbus-broker = {
          aliases = ["dbus.service"];
          reloadIfChanged = true;
          restartTriggers = [config.environment.etc."dbus-1".source];
          unitConfig.RequiresMountsFor = "/tmp";
        };
        polkit.reloadTriggers = [
          config.environment.etc."polkit-1/rules.d/10-hull.rules".source
          config.system.path
        ];
        "getty@" = {
          aliases = ["autovt@.service"];
          restartIfChanged = false;
          serviceConfig.ExecStart = [
            ""
            "${pkgs.util-linux}/bin/agetty --login-program ${pkgs.shadow}/bin/login --noissue --noclear --keep-baud %I 115200,38400,9600 $TERM"
          ];
        };
        "serial-getty@" = {
          restartIfChanged = false;
          serviceConfig.ExecStart = [
            ""
            "${pkgs.util-linux}/bin/agetty --login-program ${pkgs.shadow}/bin/login --noissue %I --keep-baud $TERM"
          ];
        };
        wrappers = {
          description = "Programs that run as another user";
          wantedBy = ["sysinit.target"];
          before = ["sysinit.target" "shutdown.target"];
          conflicts = ["shutdown.target"];
          unitConfig = {
            DefaultDependencies = false;
            RequiresMountsFor = "/run/wrappers";
          };
          serviceConfig.Type = "oneshot";
          script = ''
            chmod 755 /run/wrappers
            new=$(mktemp -d /run/wrappers/XXXXXXXXXX)
            chmod a+rx "$new"
            cd "$new"
            ${lib.concatStrings (lib.mapAttrsToList wrap config.security.wrappers)}
            old=$(readlink -f /run/wrappers/bin || true)
            ln -sfn "$new" /run/wrappers/next
            mv -T /run/wrappers/next /run/wrappers/bin
            [ "$old" = /run/wrappers/bin ] || rm -rf "$old"
          '';
        };
      };
      sockets.polkit-agent-helper.wantedBy = ["sockets.target"];
      mounts.run-wrappers = {
        mountConfig = {
          What = "tmpfs";
          Where = "/run/wrappers";
          Type = "tmpfs";
          Options = "nodev,mode=755,size=50%";
        };
      };
      user = {
        sockets.dbus.wantedBy = ["sockets.target"];
        services.dbus-broker = {
          aliases = ["dbus.service"];
          reloadIfChanged = true;
        };
      };
    };
  };
}
