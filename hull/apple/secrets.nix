# Secrets are in memory only. One JSON of all of them, and jq puts each where it is asked for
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
      mode = opt types.str "0400";
      path = opt types.str "${at}/${name}";
    };
  };
  template.options.content = opt types.lines "";

  put = one: said: let
    at = "$new/${lib.removePrefix "/run/secrets/" one.path}";
  in ''
    ${said} >"${at}"; chown ${one.owner} "${at}"; chmod ${one.mode} "${at}"'';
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

    system.start = ''
      (
        set -o pipefail; umask 077
        all=/run/secrets.d
        mkdir -p $all
        mount | grep -q "on /private/var$all " || mount_tmpfs -o nosuid,noexec,nodev -s 16m $all
        chmod 751 $all
        new=$(mktemp -d $all/XXXXXXXX); trap 'rm -rf "$new"' EXIT
        mkdir "$new/rendered"; chmod 751 "$new" "$new/rendered"

        plain=$(SOPS_AGE_KEY_FILE=${cfg.age.keyFile} ${lib.getExe pkgs.sops} decrypt --output-type json ${cfg.defaultSopsFile})
        secret() { printf %s "$plain" | ${lib.getExe pkgs.jq} -ej --arg name "$1" '.[$name]'; }
        filled() { printf %s "$plain" | ${lib.getExe pkgs.jq} -j --rawfile text "$1" --argjson names '${builtins.toJSON (lib.mapAttrs' (name: value: lib.nameValuePair value name) cfg.placeholder)}' '. as $all | reduce ($names | to_entries[]) as $one ($text; split($one.key) | join($all[$one.value]))'; }
        ${lib.concatLines (lib.mapAttrsToList (name: one: put one "secret ${lib.escapeShellArg name}") cfg.secrets)}
        ${lib.concatLines (lib.mapAttrsToList (name: one: put one "filled ${pkgs.writeText name one.content}") cfg.templates)}

        was=$(readlink /run/secrets || true)
        (umask 022; ln -sfn "$new" /run/secrets); trap - EXIT
        case $was in $all/*) [ "$was" = "$new" ] || rm -rf "$was" ;; esac
      )
    '';
  };
}
