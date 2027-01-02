# What has to be there before something new is taken for good, whoever made it: lists of derivations, each list for who has the
# one before. A check is passed when its output is in the store, so nobody keeps a list of what passed, and what Nix makes the
# same of is not checked again. `was` is what there is, `now` what is new: a whole copy of this repository each
{
  was,
  now,
  host,
}: let
  before = import was;
  after = import now;
  inherit (after.${host}) workshop;
  system = c: c.${host}.config.system.build.toplevel;

  program = import (now + "/ika/program.nix") workshop;
  # what has to do well, where; what it says is in the log
  passes = name: tools: environment: at: words: let
    args = ["${program {}}" "pass" at (placeholder "out")] ++ words;
  in
    derivation (environment
      // (
        if host == "orion"
        then {
          inherit name;
          system = "x86_64-linux";
          builder = workshop.kit.room;
          args = builtins.concatMap (p: ["-usr" p]) (workshop.whole tools ++ [workshop.ground]) ++ args;
          PATH = "/usr/bin";
        }
        else {
          inherit name;
          system = "aarch64-darwin";
          builder = builtins.head args;
          args = builtins.tail args;
          PATH = builtins.concatStringsSep ":" (map (t: "${t}/bin") tools ++ ["/usr/bin" "/bin"]);
        }
      ));

  tree = builtins.path {
    name = "tree";
    path = now;
    filter = file: _: baseNameOf file != ".git";
  };
  days = import (now + "/test/days.nix") {inherit was now;};
in {
  quick = [
    (passes "in-order" (with workshop.packages; [alejandra ast-grep helix nib nix]) {NIX_CONFIG = "experimental-features = nix-command\nstore = dummy://";} tree ["${program {}}" "fmt" "--check"])
    (passes "ika-tests" [] {} "/" ["${program {test = true;}}"])
  ];
  # lepus is only looked at from orion: what is built for it can only be built there. What orion is can only be worked out here
  whole =
    if host == "orion"
    then builtins.seq (system after // {inherit (after.lepus.config.system.build.toplevel) drvPath;}).drvPath [
      (system after)
      (import (now + "/packages/needs.nix") {
        was = before;
        now = after;
      })
    ]
    else [(system after)];
  days =
    if host == "orion"
    then [days.update days.orion days.desktop days.boot]
    else [];
}
