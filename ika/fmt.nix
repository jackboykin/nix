# The rules, as ast-grep reads them: it wants YAML, and so takes JSON
{
  grammars, # where they are
  lib, # and what a library is called there
}: let
  inherit (import ../dev/rules.nix) rules tests;
  documents = list: builtins.concatStringsSep "\n---\n" (map builtins.toJSON list);
  language = name: {
    libraryPath = "${grammars}/${name}.${lib}";
    extensions = [name];
  };
in {
  files = {
    "sgconfig.yml" = builtins.toJSON {
      ruleDirs = ["rules"];
      testConfigs = [{testDir = "tests";}];
      customLanguages = {
        nu = language "nu";
        toml = language "toml";
      };
    };
    "fixes.yml" = documents (builtins.filter (rule: rule ? fix) rules);
    rules."all.yml" = documents rules;
    tests."all.yml" = documents tests;
  };
}
