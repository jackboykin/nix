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
      requiredBy = strings;
      wantedBy = strings;
      reloadTriggers = opt (types.listOf types.raw) [];
      restartTriggers = opt (types.listOf types.raw) [];
    };

  service = {config, ...}: {
    options = {
      environment = opt (types.attrsOf types.str) {};
      path = opt (types.listOf (types.either types.package types.str)) [];
      script = opt types.lines "";
      startAt = opt types.str "";
      notSocketActivated = flag false;
      reloadIfChanged = flag false;
      restartIfChanged = flag true;
      stopIfChanged = flag true;
    };
    config.serviceConfig = lib.mkMerge [
      (lib.mkIf (config.script != "") {
        ExecStart = lib.getExe (pkgs.writeShellScriptBin "start" "set -e\n${config.script}");
      })
      (lib.mkIf (config.path != [] || config.script != "") {
        Environment = let
          path = config.path ++ [pkgs.coreutils pkgs.findutils pkgs.gnugrep pkgs.gnused pkgs.systemd];
        in ["PATH=${lib.makeBinPath path}:${lib.makeSearchPath "sbin" path}"];
      })
      (lib.mkIf (config.environment != {}) {
        Environment = lib.mapAttrsToList (name: value: builtins.toJSON "${name}=${value}") config.environment;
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
  digest = triggers: builtins.hashString "sha256" (builtins.unsafeDiscardStringContext (toString triggers));

  text = kind: unit: let
    heading = lib.toSentenceCase kind;
    marks = lib.filterAttrs (_: on: on) {
      X-NotSocketActivated = unit.notSocketActivated or false;
      X-ReloadIfChanged = unit.reloadIfChanged or false;
    };
    unmarks = lib.filterAttrs (_: on: !on) {
      X-RestartIfChanged = unit.restartIfChanged or true;
      X-StopIfChanged = unit.stopIfChanged or true;
    };
  in
    section "Unit" (
      lib.optionalAttrs (unit.description != "") {Description = unit.description;}
      // lib.mapAttrs' (name: key: lib.nameValuePair key (toString unit.${name}))
      (lib.filterAttrs (name: _: unit.${name} != []) dependencies)
      // lib.optionalAttrs (unit.reloadTriggers != []) {X-Reload-Triggers = digest unit.reloadTriggers;}
      // lib.optionalAttrs (unit.restartTriggers != []) {X-Restart-Triggers = digest unit.restartTriggers;}
      // unit.unitConfig
    )
    + lib.optionalString (kind != "target") (section heading (marks // unmarks // unit."${kind}Config"));
in rec {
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

  build = {
    name,
    scope,
    upstream,
    packages,
    units,
    links ? {},
  }: let
    on = lib.filterAttrs (_: unit: unit.enable) units;
    each = attr: to: lib.concatLists (lib.mapAttrsToList (name: unit: map (to name) unit.${attr}) on);
  in
    pkgs.runCommand name {
      __structuredAttrs = true;
      preferLocalBuild = true;
      allowSubstitutes = false;
      inherit packages upstream;
      from = "${pkgs.systemd}/example/systemd/${scope}";
      texts = lib.mapAttrs (_: unit: unit.text) on;
      dropins = lib.attrNames (lib.filterAttrs (_: unit: unit.dropin) on);
      masked = lib.attrNames (lib.filterAttrs (_: unit: !unit.enable) units);
      links =
        lib.listToAttrs (
          each "aliases" (name: alias: lib.nameValuePair alias name)
          ++ each "wantedBy" (name: by: lib.nameValuePair "${by}.wants/${name}" "../${name}")
          ++ each "requiredBy" (name: by: lib.nameValuePair "${by}.requires/${name}" "../${name}")
        )
        // links;
    } ''
      mkdir $out
      for unit in "''${upstream[@]}"; do
        [ -e "$from/$unit" ] || { echo "systemd no longer ships $unit" >&2; exit 1; }
        if [ -L "$from/$unit" ]; then cp -d "$from/$unit" $out; else ln -s "$from/$unit" $out; fi
      done
      for link in "$from"/*.wants/*; do
        wants=$(basename "''${link%/*}")
        if [ -e "$out/''${link##*/}" ] && [ -e "$out/''${wants%.wants}" ]; then
          mkdir -p "$out/$wants"
          cp -d "$link" "$out/$wants"
        fi
      done
      for package in "''${packages[@]}"; do
        for unit in "$package"/{etc,lib}/systemd/${scope}/*; do
          case $unit in *.wants | *'*') ;; *) cp -rsn "$unit" $out ;; esac
        done
      done
      for unit in "''${!texts[@]}"; do
        if [ -e "$out/$unit" ] || [[ " ''${dropins[*]} " == *" $unit "* ]]; then
          mkdir -p "$out/$unit.d"
          printf %s "''${texts[$unit]}" > "$out/$unit.d/hull.conf"
        else
          printf %s "''${texts[$unit]}" > "$out/$unit"
        fi
      done
      for unit in "''${masked[@]}"; do ln -sf /dev/null "$out/$unit"; done
      for link in "''${!links[@]}"; do
        mkdir -p "$(dirname "$out/$link")"
        ln -sfn "''${links[$link]}" "$out/$link"
      done
      if dangling=$(find $out -xtype l ! -lname /dev/null | grep .); then
        echo "units point nowhere: $dangling" >&2
        exit 1
      fi
    '';
}
