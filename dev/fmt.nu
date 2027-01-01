#!/usr/bin/env nu

const here = path self .
const repo = path self ..
const apart = [halfsong packages ika test dev]

def pass [lint: record, dir: path, check: bool] {
  let write = {|file, docs|
    $docs | each { to json --raw } | str join "\n---\n" | save --force ($dir | path join $file)
  }

  mkdir ($dir | path join rules) ($dir | path join tests)
  let nixpkgs = "import ./packages/pin.nix (builtins.fromJSON (builtins.readFile ./pins.json)).nixpkgs"
  let grammars = $"with \(import \(($nixpkgs)) {}).tree-sitter-grammars; [tree-sitter-nu tree-sitter-toml]"
  let languages = nix build --impure --no-link --print-out-paths --expr $grammars
  | lines
  | zip [nu toml]
  | reduce --fold {} {|it, all| $all | insert $it.1 {libraryPath: $"($it.0)/parser", extensions: [$it.1]} }
  do $write sgconfig.yml [{ruleDirs: [rules], testConfigs: [{testDir: tests}], customLanguages: $languages}]
  do $write rules/all.yml $lint.rules
  do $write tests/all.yml $lint.tests
  do $write fixes.yml ($lint.rules | where fix? != null)

  let tests = ast-grep test --custom-languages allow --config ($dir | path join sgconfig.yml) --skip-snapshot-tests | complete
  if $tests.exit_code != 0 { error make --unspanned {msg: $tests.stdout} }

  let exclude = $apart | each {|name| [--exclude $"./($name)"]} | flatten
  let globs = $apart | each {|name| [--globs $"!($name)"]} | flatten
  if $check {
    alejandra --quiet --check ...$exclude .
  } else {
    alejandra --quiet ...$exclude .
    ast-grep scan --rule ($dir | path join fixes.yml) --update-all ...$globs .
    alejandra --quiet ...$exclude .
  }
  ast-grep scan --custom-languages allow --config ($dir | path join sgconfig.yml) ...$globs .
  nib check --ignore shadowed-binding ...(if $check { [] } else { [--fix] }) .
}

def main [tree: path = $repo, --check] {
  cd $tree
  let lint = nix eval --json --file ($here | path join rules.nix) | from json
  let dir = mktemp -d -t ast-grep.XXXXXX
  try { pass $lint $dir $check } catch {|e|
    rm -rf $dir
    error make --unspanned {msg: $e.msg}
  }
  rm -rf $dir
}
