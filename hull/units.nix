{
  lib,
  opt,
  pkgs,
}: let
  inherit (lib) types;
  atom = types.oneOf [types.bool types.int types.float types.str types.path];
  settings = opt (types.attrsOf (types.either atom (types.listOf atom))) {};
  strings = opt (types.listOf types.str) [];
  flag = opt types.bool;

  dependencies = {
    after = "After";
    before = "Before";
    bindsTo = "BindsTo";
    conflicts = "Conflicts";
    requires = "Requires";
    wants = "Wants";
  };

  common =
    lib.mapAttrs (_: _: strings) dependencies
    // {
      enable = flag true;
      dropin = flag false;
      description = opt types.str "";
      unitConfig = settings;
      aliases = strings;
      wantedBy = strings;
      restartTriggers = opt (types.listOf types.raw) [];
    };

  service = {config, ...}: {
    options = {
      environment = opt (types.attrsOf types.str) {};
      script = opt types.lines "";
      startAt = opt types.str "";
      reloadIfChanged = flag false;
      restartIfChanged = flag true;
      forEveryone = flag false;
      early = flag false;
    };
    config = lib.mkMerge [
      (lib.mkIf (config.script != "") {
        serviceConfig.ExecStart = lib.getExe (
          pkgs.writeShellScriptBin "start" "set -e\n${config.script}"
        );
      })
      (lib.mkIf (config.environment != {}) {
        serviceConfig.Environment = lib.mapAttrsToList (name: value: builtins.toJSON "${name}=${value}") config.environment;
      })
      (lib.mkIf (config.startAt != "") {serviceConfig.Type = "oneshot";})
      (lib.mkIf config.early {
        wantedBy = ["sysinit.target"];
        before = lib.mkAfter ["sysinit.target" "shutdown.target"];
        conflicts = ["shutdown.target"];
        unitConfig.DefaultDependencies = false;
        serviceConfig = {
          Type = lib.mkDefault "oneshot";
          RemainAfterExit = lib.mkDefault true;
        };
      })
    ];
  };

  kinds = {
    mounts = "mount";
    services = "service";
    slices = "slice";
    sockets = "socket";
    targets = "target";
    timers = "timer";
  };

  value = value:
    if lib.isBool value
    then lib.boolToString value
    else "${toString value}";
  section = name: attrs:
    lib.optionalString (attrs != {}) (lib.concatLines (
      ["[${name}]"]
      ++ lib.concatLists (
        lib.mapAttrsToList (key: list: map (item: "${key}=${value item}") (lib.toList list)) attrs
      )
      ++ [""]
    ));
  digest = triggers: let
    text = builtins.toJSON triggers;
    spoken = toString (lib.attrNames (builtins.getContext text));
  in
    builtins.hashString "sha256" (builtins.unsafeDiscardStringContext "${text} ${spoken}");

  text = kind: unit: let
    heading = lib.toSentenceCase kind;
    marks =
      lib.optionalAttrs (unit.reloadIfChanged or false) {X-ReloadIfChanged = true;}
      // lib.optionalAttrs (!(unit.restartIfChanged or true)) {X-RestartIfChanged = false;};
  in
    section "Unit" (
      lib.optionalAttrs (unit.description != "") {Description = unit.description;}
      // lib.mapAttrs' (name: key: lib.nameValuePair key (toString unit.${name}))
      (lib.filterAttrs (name: _: unit.${name} != []) dependencies)
      // lib.optionalAttrs (unit.restartTriggers != []) {X-Restart-Triggers = digest unit.restartTriggers;}
      // unit.unitConfig
    )
    + lib.optionalString (kind != "target") (section heading (marks // unit."${kind}Config"));
in {
  inherit section;

  options =
    lib.mapAttrs (_: kind:
      opt (types.attrsOf (types.submodule [
        {options = common // lib.optionalAttrs (kind != "target") {"${kind}Config" = settings;};}
        (lib.optionalAttrs (kind == "service") service)
      ])) {})
    kinds;

  timers = lib.mapAttrs (_: unit: {
    wantedBy = ["timers.target"];
    timerConfig.OnCalendar = unit.startAt;
  });

  collect = cfg:
    lib.mergeAttrsList (lib.mapAttrsToList (plural: kind:
        lib.mapAttrs' (name: unit:
          lib.nameValuePair "${name}.${kind}" (unit // {text = text kind unit;}))
        cfg.${plural})
      kinds);

  settle = {
    scope,
    packages,
    units,
  }: let
    on = lib.filterAttrs (_: unit: unit.enable) units;
    each = attr: to: lib.concatLists (lib.mapAttrsToList (name: unit: map (to name) unit.${attr}) on);
    linked =
      each "aliases" (name: alias: {
        inherit name;
        at = alias;
        to = name;
      })
      ++ each "wantedBy" (name: by: {
        inherit name;
        at = "${by}.wants/${name}";
        to = "../${name}";
      });
  in
    pkgs.runCommand "${scope}-units" {nativeBuildInputs = packages;} ''
      mkdir $out
      cd $out
      there() { [ -e "/usr/lib/systemd/${scope}/$1" ]; }
      unit() {
        to=$1
        if there "$1" || [ "$2" ]; then mkdir -p "$1.d"; to=$1.d/hull.conf; fi
        cat >"$to"
      }
      ${lib.concatLines (lib.mapAttrsToList (name: unit: ''
          unit '${name}' '${lib.optionalString unit.dropin "part"}' <<'END-OF-UNIT'
          ${unit.text}
          END-OF-UNIT'')
        on)}
      link() {
        there "$1" || [ -e "$1" ] || [[ $1 == *@*.* ]] || { echo "$2 points to $1, and nobody has that" >&2; exit 1; }
        [ ! -L "/usr/lib/systemd/${scope}/$2" ] || return 0
        mkdir -p "$(dirname "$2")"
        ln -sfn "$3" "$2"
      }
      ${lib.concatMapStringsSep "\n" (name: "mkdir -p '${name}.d'; echo '[Service]' >'${name}.d/view.conf'") (
        lib.attrNames (lib.filterAttrs (_: unit: unit.forEveryone or false) on)
      )}
      ${lib.concatMapStringsSep "\n" (name: "ln -s /dev/null '${name}'") (
        lib.attrNames (lib.filterAttrs (_: unit: !unit.enable) units)
      )}
      ${lib.concatMapStringsSep "\n" (l: "link '${l.name}' '${l.at}' '${l.to}'") linked}
    '';
}
