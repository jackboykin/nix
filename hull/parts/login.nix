{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  linux = name: "${pkgs.pam}/lib/security/pam_${name}.so";

  check = {
    auth = ["required ${linux "unix"}"];
    account = ["required ${linux "unix"}"];
  };
  session = lines:
    check
    // {
      session = ["required ${linux "env"} conffile=/etc/pam/environment readenv=0"] ++ lines;
    };
  seat = session ["optional ${pkgs.systemd}/lib/security/pam_systemd.so"];
  deny = lib.genAttrs ["auth" "account" "password" "session"] (
    _: ["required ${linux "warn"}" "required ${linux "deny"}"]
  );
  text = stack:
    lib.concatLines (
      lib.concatLists (lib.mapAttrsToList (type: map (line: "${type} ${line}")) stack)
    );

  cfg = config.security.wrappers;
  place = "/run/wrappers/${builtins.hashString "sha256" (builtins.unsafeDiscardStringContext (builtins.toJSON cfg))}";
  wrap = name: wrap: ''
    cp ${wrap.source} ${name}
    chmod 0000 ${name}
    chown root:${wrap.group} ${name}
    chmod ${wrap.permissions} ${name}
    ${
      if wrap.capabilities == ""
      then "chmod u+s ${name}"
      else "setcap ${wrap.capabilities} ${name}"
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
        other = deny;
      };
      wrappers = {
        unix_chkpwd = root "${pkgs.pam.package}/bin/unix_chkpwd";
        fusermount3 = root "${pkgs.fuse3.package}/bin/fusermount3";
      };
    };

    environment = {
      etc =
        lib.mapAttrs' (name: stack: lib.nameValuePair "pam.d/${name}" {text = text stack;}) config.security.pam
        // {
          "polkit-1/rules.d/10-hull.rules".text = ''
            polkit.addAdminRule(function(action, subject) { return ["unix-group:wheel"]; });
            ${config.security.polkit}
          '';
        };

      usr =
        lib.mapAttrs' (name: _: lib.nameValuePair "bin/${name}" "${place}/${name}") cfg
        // {
          "lib/view/wrappers" = pkgs.writeShellScript "wrappers" ''
            set -e
            [ ! -e ${place} ] || exit 0
            new=$(mktemp -d /run/wrappers/XXXXXXXXXX)
            chmod a+rx "$new"
            cd "$new"
            ${lib.concatStrings (lib.mapAttrsToList wrap cfg)}
            mv -T "$new" ${place}
          '';
        };
      systemPackages = with pkgs; [dbus dbus-broker polkit];
    };
    users.users = {
      dbus = {};
      polkitd = {};
    };

    systemd = {
      services = {
        dbus-broker.reloadIfChanged = true;
        polkit.restartTriggers = [config.environment.etc."polkit-1/rules.d/10-hull.rules".source];
        "getty@" = {
          aliases = ["autovt@.service"];
          restartIfChanged = false;
          serviceConfig.ExecStart = [
            ""
            "-/usr/bin/agetty --noissue --noreset --noclear - \${TERM}"
          ];
        };
        debug-shell.restartIfChanged = false;
        "serial-getty@" = {
          restartIfChanged = false;
          serviceConfig.ExecStart = [
            ""
            "-/usr/bin/agetty --noissue --noreset --noclear --keep-baud 115200,57600,38400,9600 - \${TERM}"
          ];
        };
        wrappers = {
          description = "Programs that run as another user";
          early = true;
          unitConfig.RequiresMountsFor = "/run/wrappers";
          serviceConfig.ExecStart = "/usr/lib/view/wrappers";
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
      user.services.dbus-broker.reloadIfChanged = true;
    };
  };
}
