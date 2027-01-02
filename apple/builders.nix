# What the configuration writes files and scripts with. The names are those orion has in hull/builders.nix
{
  lib,
  workshop,
}: let
  inherit (workshop) packages plain written;
  inherit (import ../hull/names.nix) names programs;
  toml = import ../hull/toml.nix lib;

  real = lib.filter (tool: !(tool ? given));
  onPath = tools: lib.concatMapStringsSep ":" (tool: "${tool}/bin") (real tools);
  known =
    lib.mapAttrs (
      name: package:
        if lib.isDerivation package
        then package // {meta.mainProgram = programs.${name} or name;}
        else package
    )
    packages;

  runCommand = name: environment: command:
    plain name {
      inherit command;
      passAsFile = ["command"];
      PATH = "${onPath ((environment.nativeBuildInputs or []) ++ [packages.coreutils])}:/usr/bin:/bin:/usr/sbin:/sbin";
      HOME = "/homeless-shelter";
    } ". $commandPath";
  files = name: tree:
    runCommand name {} (lib.concatLines (["mkdir -p $out"]
      ++ lib.mapAttrsToList (to: from: "mkdir -p \"$out/${dirOf to}\"; ln -s ${lib.escapeShellArg "${from}"} \"$out/${to}\"") tree));
  # Apple's bash is the one that is always there, and an old one
  script = name: to: text:
    runCommand name {} ''
      mkdir -p $(dirname $out${to})
      { echo '#!/bin/bash'; cat ${written "${name}-script" text}; } >$out${to}
      chmod 555 $out${to}
      /bin/bash -n $out${to}
    ''
    // {meta.mainProgram = name;};
in
  known
  // lib.mapAttrs (_: name: known.${name}) names
  // {
    inherit runCommand onPath;
    nushell = known.nushell // {shellPath = "/bin/nu";};
    stdenv.hostPlatform.isDarwin = true;
    writeText = written;
    writeTextDir = path: text: files (baseNameOf path) {${path} = written (baseNameOf path) text;};
    writeShellScript = name: script name "";
    writeShellScriptBin = name: script name "/bin/${name}";
    writeShellApplication = {
      name,
      text,
      runtimeInputs ? [],
    }:
      script name "/bin/${name}" ''
        set -o errexit -o nounset -o pipefail
        export PATH="${onPath runtimeInputs}:$PATH"
        ${text}'';
    fetchurl = {
      url,
      sha256,
    }:
      import ../packages/file.nix url "sha256:${sha256}";
    linkFarm = name: tree:
      files name (
        if lib.isList tree
        then lib.listToAttrs (map (one: lib.nameValuePair one.name one.path) tree)
        else tree
      );
    formats = {
      toml = _: {generate = name: value: written name (toml value);};
      json = _: {
        type = lib.types.json;
        generate = name: value: written name (builtins.toJSON value);
      };
    };
  }
