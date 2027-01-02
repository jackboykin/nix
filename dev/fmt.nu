#!/usr/bin/env nu

const here = path self .
const repo = path self ..
const apart = [halfsong apple packages ika test dev]

def pass [lint: record, dir: path, check: bool] {
  let write = {|file, docs|
    $docs | each { to json --raw } | str join "\n---\n" | save --force ($dir | path join $file)
  }

  mkdir ($dir | path join rules) ($dir | path join tests)
  # Helix has every grammar built
  let runtimes = ^hx --health | ansi strip | parse --regex 'Runtime directories: (?<all>.*)' | get 0.all | split row ';'
  let languages = [nu toml]
  | reduce --fold {} {|it, all| $all | insert $it {libraryPath: ($runtimes | each {|dir| glob $"($dir)/grammars/($it).{so,dylib}" } | flatten | first), extensions: [$it]} }
  do $write sgconfig.yml [{ruleDirs: [rules], testConfigs: [{testDir: tests}], customLanguages: $languages}]
  do $write rules/all.yml $lint.rules
  do $write tests/all.yml $lint.tests
  do $write fixes.yml ($lint.rules | where fix? != null)

  let tests = ast-grep test --custom-languages allow --config ($dir | path join sgconfig.yml) --skip-snapshot-tests | complete
  if $tests.exit_code != 0 { error make --unspanned {msg: ($tests.stdout + $tests.stderr)} }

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
