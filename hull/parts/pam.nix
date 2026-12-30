{
  config,
  lib,
  pkgs,
  ...
}: let
  linux = name: "${pkgs.linux-pam}/lib/security/pam_${name}.so";
  systemd = "${config.systemd.package}/lib/security/pam_systemd.so";
  env = "${linux "env"} conffile=/etc/pam/environment readenv=0";

  check = {
    auth = ["required ${linux "unix"}"];
    account = ["required ${linux "unix"}"];
  };
  session = lines: check // {session = ["required ${env}" "required ${linux "loginuid"}"] ++ lines;};
  deny = lib.genAttrs ["auth" "account" "password" "session"] (
    _: ["required ${linux "warn"}" "required ${linux "deny"}"]
  );

  stacks = {
    login = session ["optional ${systemd}"];
    systemd-user = session ["optional ${systemd}"];
    systemd-run0 = session [];
    kde = check;
    physlock = check;
    polkit-1 = check;
    other = deny;
  };

  text = stack: lib.concatLines (lib.concatLists (lib.mapAttrsToList (type: map (line: "${type} ${line}")) stack));
in {
  options.security.pam = {
    services = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      apply = _: {
        polkit-1 = {
          u2f.enable = false;
          yubicoAuth = false;
        };
      };
    };
    zfs.enable = lib.mkEnableOption "";
  };

  config = {
    environment.etc = lib.mapAttrs' (name: stack: lib.nameValuePair "pam.d/${name}" {text = text stack;}) stacks;

    security.wrappers.unix_chkpwd = {
      setuid = true;
      owner = "root";
      group = "root";
      source = "${pkgs.linux-pam}/bin/unix_chkpwd";
    };
  };
}
