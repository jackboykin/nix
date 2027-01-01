{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  cfg = config.sops;

  file = at: {name, ...}: {
    options = {
      owner = opt types.str "root";
      group = opt types.str "root";
      mode = opt types.str "0400";
      path = opt types.str "${at}/${name}";
    };
  };
  template.options.content = opt types.lines "";

  put = to: one: let
    at = lib.removePrefix "/run/secrets/" one.path;
    uid = config.users.users.${one.owner}.uid;
    inherit (config.users.groups.${one.group}) gid;
  in "put ${lib.escapeShellArg at} ${toString uid}:${toString gid} ${one.mode} \"${to}\"";
  secrets = lib.attrNames cfg.secrets;
in {
  options.sops = {
    defaultSopsFile = lib.mkOption {type = types.path;};
    age.keyFile = lib.mkOption {type = types.str;};
    secrets = opt (types.attrsOf (types.submodule (file "/run/secrets"))) {};
    templates = opt (types.attrsOf (types.submodule [(file "/run/secrets/rendered") template])) {};
    placeholder = opt (types.attrsOf types.str) {};
  };

  config = {
    sops.placeholder = lib.mapAttrs (name: _: "<secret:${builtins.hashString "sha256" name}>") cfg.secrets;

    environment.systemPackages = with pkgs; [jq sops];
    systemd.services.secrets = {
      description = "Unlock the secrets";
      early = true;
      after = ["local-fs.target"];
      forEveryone = true;
      environment.SOPS_AGE_KEY_FILE = cfg.age.keyFile;
      serviceConfig.UMask = "0077";
      script = ''
        set -o pipefail
        all=/run/secrets.d
        mkdir -p $all
        mountpoint -q $all || mount -t ramfs -o mode=0751,nodev,nosuid,noexec ramfs $all
        new=$(mktemp -d $all/XXXXXXXX)
        trap 'rm -rf "$new"' EXIT
        chmod 0751 "$new"
        mkdir -m 0751 "$new/rendered"

        plain=$(sops decrypt --output-type json ${cfg.defaultSopsFile})
        declare -A secret
        for name in ${lib.escapeShellArgs secrets}; do
          secret[$name]=$(printf %s "$plain" | jq -ej --arg name "$name" '.[$name]' && echo .)
          secret[$name]=''${secret[$name]%.}
        done

        put() {
          printf %s "$4" >"$new/$1"
          chown "$2" "$new/$1"
          chmod "$3" "$new/$1"
        }
        ${lib.concatLines (lib.mapAttrsToList (name: put "\${secret[${name}]}") cfg.secrets)}
        ${lib.concatLines (lib.mapAttrsToList (name: one: ''
            text=$(cat ${pkgs.writeText name one.content}; echo .)
            text=''${text%.}
            ${lib.concatMapStringsSep "\n" (
                name: ''text=''${text//"${cfg.placeholder.${name}}"/"''${secret[${name}]}"}''
              )
              secrets}
            ${put "$text" one}'')
          cfg.templates)}

        old=$(readlink /run/secrets || true)
        ln -sfn "$new" /run/.secrets
        mv -T /run/.secrets /run/secrets
        trap - EXIT
        [ -z "$old" ] || rm -rf "$old"
      '';
    };
  };
}
