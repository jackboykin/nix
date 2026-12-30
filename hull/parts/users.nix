{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  cfg = config.users;
  ids = lib.importJSON ./ids.json;

  str = opt types.str;
  yes = opt types.bool;

  user = {
    name,
    config,
    ...
  }: {
    options = {
      name = str name;
      uid = opt types.int ids.users.${name};
      group = str (
        if config.isNormalUser
        then "users"
        else name
      );
      extraGroups = opt (types.listOf types.str) [];
      description = str "";
      home = str (
        if config.isNormalUser
        then "/home/${name}"
        else "/var/empty"
      );
      homeMode = str "700";
      createHome = yes config.isNormalUser;
      shell = opt (types.either types.shellPackage types.path) (
        if config.isNormalUser
        then cfg.defaultUserShell
        else "/run/current-system/sw/bin/nologin"
      );
      packages = opt (types.listOf types.package) [];
      isNormalUser = yes false;
      linger = yes false;
      hashedPassword = opt (types.nullOr types.str) null;
    };
  };

  group = {name, ...}: {
    options = {
      name = str name;
      gid = opt types.int ids.groups.${name};
    };
  };

  users = lib.sort (a: b: a.uid < b.uid) (lib.attrValues cfg.users);
  groups = lib.sort (a: b: a.gid < b.gid) (lib.attrValues cfg.groups);
  lingering = lib.filter (user: user.linger) users;
  shell = user:
    if types.shellPackage.check user.shell
    then "/run/current-system/sw${user.shell.shellPath}"
    else user.shell;
  within = group: user: lib.elem group.name user.extraGroups;
  members = group:
    lib.concatMapStringsSep "," (user: user.name) (lib.filter (within group) users);
  account = user: [
    user.name
    "x"
    user.uid
    cfg.groups.${user.group}.gid
    user.description
    user.home
    (shell user)
  ];
  row = lib.concatMapStringsSep ":" toString;
  file = rows: {
    mode = "0444";
    text = lib.concatLines (map row rows);
  };
  twice = of: list: lib.length list != lib.length (lib.unique (map of list));
in {
  options.users = {
    users = opt (types.attrsOf (types.submodule user)) {};
    groups = opt (types.attrsOf (types.submodule group)) {};
    defaultUserShell = opt (types.either types.shellPackage types.path) pkgs.bashInteractive;
  };

  config = {
    users = {
      users = {
        root = {
          home = "/root";
          shell = cfg.defaultUserShell;
        };
        nobody.group = "nogroup";
      };
      groups = lib.genAttrs (lib.attrNames ids.groups) (_: {});
    };

    environment = {
      etc =
        {
          passwd = file (map account users);
          group = file (map (group: [group.name "x" group.gid (members group)]) groups);
          shadow.source = "/var/lib/shadow/shadow";
        }
        // lib.mapAttrs' (name: user:
          lib.nameValuePair "profiles/per-user/${name}" {
            source = pkgs.buildEnv {
              name = "user-environment";
              paths = user.packages;
              inherit (config.environment) pathsToLink;
              ignoreCollisions = true;
              postBuild = "find $out/bin -maxdepth 1 -name '.*-wrapped*' -type l -delete";
            };
          }) (lib.filterAttrs (_: user: user.packages != []) cfg.users);
    };

    systemd.services.shadow = {
      description = "Keep the last password file sops could write";
      wantedBy = ["sysinit.target"];
      after = ["sops-install-secrets.service"];
      before = ["sysinit.target" "shutdown.target"];
      conflicts = ["shutdown.target"];
      restartTriggers = [config.sops.templates.shadow.content];
      unitConfig.DefaultDependencies = false;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        StateDirectory = "shadow";
      };
      script = ''
        new=${config.sops.templates.shadow.path}
        if [ -s "$new" ]; then
          install -m 0440 -g shadow "$new" /var/lib/shadow/new
          mv /var/lib/shadow/new /var/lib/shadow/shadow
        fi
      '';
    };

    sops = {
      useSystemdActivation = true;
      age.sshKeyPaths = [];
      gnupg.sshKeyPaths = [];
    };

    sops.templates.shadow = {
      group = "shadow";
      mode = "0440";
      content = lib.concatLines (
        map (user: row [user.name (lib.defaultTo "!" user.hashedPassword) "1::::::"]) users
      );
    };

    systemd.tmpfiles.settings =
      lib.listToAttrs (map (user:
        lib.nameValuePair user.home {
          d = {
            user = user.name;
            inherit (user) group;
            mode = user.homeMode;
          };
        }) (lib.filter (user: user.createHome) users))
      // {
        "/var/lib/systemd/linger".d.mode = "0755";
      }
      // lib.listToAttrs (
        map (user: lib.nameValuePair "/var/lib/systemd/linger/${user.name}" {f.mode = "0644";}) lingering
      );

    assertions = [
      {
        assertion = !twice (user: user.uid) users && !twice (group: group.gid) groups;
        message = "users: two accounts share an id";
      }
      {
        assertion =
          lib.all (
            user: cfg.groups ? ${user.group} && lib.all (group: cfg.groups ? ${group}) user.extraGroups
          )
          users;
        message = "users: someone is in a group that does not exist";
      }
    ];
  };
}
