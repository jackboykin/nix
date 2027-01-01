{
  lib,
  workshop,
}: let
  inherit (builtins) appendContext getContext toJSON unsafeDiscardStringContext;
  inherit (workshop) kit;

  reading = outPath: d: let
    self =
      d
      // {
        inherit outPath;
        outputSpecified = true;
      };
  in
    self;

  chained = name: package:
    reading (appendContext "/usr" (getContext "${package}")) package
    // {
      chained = true;
      inherit package;
      meta.mainProgram = programs.${name} or name;
    };
  inherit (import ./names.nix) names programs;
  packages = lib.mapAttrs chained (lib.filterAttrs (_: lib.isDerivation) workshop.packages);

  all = lib.listToAttrs (map (package: lib.nameValuePair (unsafeDiscardStringContext package.drvPath) package) (
    lib.filter lib.isDerivation (lib.attrValues workshop.packages)
  ));
  spoken = value: getContext (toJSON value);
  packagesOf = value: workshop.whole (lib.attrValues (lib.intersectAttrs (spoken value) all));
  passing = value: made: reading (appendContext "${made}" (lib.intersectAttrs all (spoken value))) made;

  writeText = name: text: passing text (kit.written (unsafeDiscardStringContext name) text);

  everyday = workshop.whole (with workshop.packages; [bash coreutils]) ++ [workshop.busybox workshop.ground];
  layers = packages:
    if lib.length packages <= 400
    then packages
    else
      lib.take 300 packages
      ++ [
        (derivation {
          name = "joined";
          system = "x86_64-linux";
          builder = kit.room;
          args =
            lib.concatMap (package: ["-usr" package]) everyday
            ++ ["/usr/bin/bash" "-euc" "mkdir $out; for package; do cp -rs --update=none --no-preserve=mode $package/. $out; done" "joined"]
            ++ map (package: "${package}") (lib.drop 300 packages);
          PATH = "/usr/bin";
        })
      ];
  runCommand = called: environment: command: let
    name = unsafeDiscardStringContext called;
    tools = environment.nativeBuildInputs or [];
    given = removeAttrs environment ["nativeBuildInputs"];
    speaks = [tools given command];
    others = lib.filter (tool: !(tool ? chained) && !(all ? ${unsafeDiscardStringContext tool.drvPath})) tools;
  in
    passing speaks (derivation (given
      // {
        inherit name;
        system = "x86_64-linux";
        builder = kit.room;
        args =
          lib.concatMap (package: ["-usr" package]) (
            layers (workshop.whole (others ++ packagesOf speaks ++ everyday))
          )
          ++ ["/usr/bin/bash" "-euc" ". ${writeText "${name}-command" command}"];
        PATH = "/usr/bin";
        HOME = "/build";
        LC_ALL = "C";
        preferLocalBuild = true;
        allowSubstitutes = false;
      })
    // {inherit name;});
  files = name: tree:
    runCommand name {} (lib.concatLines (["mkdir -p $out"]
      ++ lib.mapAttrsToList (
        to: from: "mkdir -p $out/${dirOf to}; ln -s ${from} $out/${lib.escapeShellArg to}"
      )
      tree));
  named = program: made: made // {meta.mainProgram = unsafeDiscardStringContext program;};
  script = called: to: text: let
    name = unsafeDiscardStringContext called;
  in
    runCommand name {} ''
      mkdir -p $(dirname $out${to})
      cp ${writeText "${name}-script" text} $out${to}
      chmod 555 $out${to}
      bash -n $out${to}
    '';

  toml = let
    key = name:
      if builtins.match "[A-Za-z0-9_-]+" name != null
      then name
      else toJSON name;
    inline = value:
      if lib.isAttrs value && !lib.isDerivation value
      then "{ ${lib.concatStringsSep ", " (lib.mapAttrsToList (name: value: "${key name} = ${inline value}") value)} }"
      else if lib.isList value
      then "[${lib.concatMapStringsSep ", " inline value}]"
      else toJSON value;
    isTable = value: lib.isAttrs value && !lib.isDerivation value;
    isTables = value: lib.isList value && value != [] && lib.all isTable value;
    body = path: table: let
      plain = lib.filterAttrs (_: value: value != null && !isTable value && !isTables value) table;
      at = name: lib.concatMapStringsSep "." key (path ++ [name]);
    in
      lib.concatLines (lib.mapAttrsToList (name: value: "${key name} = ${inline value}") plain)
      + lib.concatStrings (
        lib.mapAttrsToList (name: value: "\n[${at name}]\n${body (path ++ [name]) value}") (
          lib.filterAttrs (_: isTable) table
        )
      )
      + lib.concatStrings (
        lib.mapAttrsToList (
          name: lib.concatMapStrings (value: "\n[[${at name}]]\n${body (path ++ [name]) value}")
        ) (
          lib.filterAttrs (_: isTables) table
        )
      );
  in
    body [];
  onPath = tools:
    lib.foldl' (path: tool: lib.addContextFrom "${tool}" path) (
      lib.concatStringsSep ":" (lib.unique (map (tool: "${tool}/bin") tools))
    )
    tools;
  shell = packages.bash // {shellPath = "/bin/bash";};
in
  packages
  // lib.mapAttrs (_: name: packages.${name}) names
  // {
    inherit packagesOf writeText runCommand onPath;
    bash = shell;
    nushell = packages.nushell // {shellPath = "/bin/nu";};
    stdenv.hostPlatform.isDarwin = false;
    writeTextDir = path: text: files (baseNameOf path) {${path} = writeText (baseNameOf path) text;};
    writeShellScript = name: text: script name "" "#!/usr/bin/bash\n${text}";
    writeShellScriptBin = name: text: named name (script name "/bin/${name}" "#!/usr/bin/bash\n${text}");
    writeShellApplication = {
      name,
      text,
      runtimeInputs ? [],
    }:
      named name (script name "/bin/${name}" ''
        #!/usr/bin/bash
        set -o errexit -o nounset -o pipefail
        export PATH="${onPath runtimeInputs}:$PATH"
        ${text}'');
    linkFarm = files;
    formats = {
      toml = _: {generate = name: value: writeText name (toml value);};
      json = _: {
        type = lib.types.json;
        generate = name: value: writeText name (toJSON value);
      };
    };
  }
