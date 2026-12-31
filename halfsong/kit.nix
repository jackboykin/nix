# How a step is built: a program that is given what to write and what to read.
{
  compile, # name: flags: file: assembly
  as,
  ld,
  start,
  libc,
  ...
}@given: let
  step = name: builder: args:
    derivation {
      inherit name builder args;
      system = "x86_64-linux";
    };
in rec {
  inherit (builtins) concatMap concatStringsSep toFile;

  inherit compile as ld step start libc;
  out = placeholder "out";
  run = name: builder: args: step name builder ([out] ++ args);

  # a file's own name, without what the store put before it
  title = file: let
    base = baseNameOf (builtins.unsafeDiscardStringContext file);
    made = builtins.match "[a-z0-9]{32}-(.*)" base;
  in
    if made == null
    then base
    else builtins.head made;

  include = "-I${./libc/include}";
  objectBy = compile: flags: file: run "${title file}.o" as [(compile "${title file}.s" (flags ++ [include]) file)];
  object = objectBy compile;
  program = name: objects: run name ld ([start] ++ objects ++ [libc]);
  tool = name: program name [(object [] (./tools + "/${name}.c"))];

  runner = given.runner or (tool "run");
  awk = given.awk or (tool "awk");

  # what a command prints; what it leaves in a new directory, having read `reads`, whose
  # names may be hidden inside the program; and a directory of files from anywhere
  printed = name: command: run name runner command;
  left = name: reads: command:
    derivation {
      inherit name reads;
      system = "x86_64-linux";
      builder = runner;
      args = ["-in" out] ++ command;
    };
  tree = name: files: step name runner (["-tree" out] ++ concatMap (f: [f.name f.path]) files);
  # may speak of what is built, and be longer than the 128 KB that fit in one word
  written = name: content: let
    words = at: if at < builtins.stringLength content then [(builtins.substring at 100000 content)] ++ words (at + 100000) else [];
  in
    step name runner (["-text" out] ++ words 0);
  named = name: path: {inherit name path;};
  generated = name: command: named name (printed (builtins.replaceStrings ["+"] ["x"] (baseNameOf name)) command);
  text = name: content: named name (toFile (baseNameOf name) content);

  lines = concatStringsSep "\n";
  includes = names: lines (map (n: "#include \"${n}.h\"") names);
}
