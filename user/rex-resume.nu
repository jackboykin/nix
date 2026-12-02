#!/usr/bin/env nu

const file = "records.json"

def --wrapped rex [...rest] {
  let out = ^rex --autostart=false ...$rest | complete
  if $out.exit_code != 0 { error make --unspanned {msg: ($out.stderr | str trim)} }
  $out.stdout
}

def records [] {
  rex block ls --all --quiet --short=false | lines
  | each {|block|
    try { rex block call -s $block -b $block program_resume_records | from json | get records } catch { [] }
    | where {|r| ($r.chosen? | default false) and ($r.trusted? | default false) }
    | each {|r| {block: $block, cwd: $r.cwd?, command: $r.command} }
  }
  | flatten
}

def save-records [] {
  let path = $env.STATE_DIRECTORY | path join $file
  let new = records | to json
  if $new != (try { open --raw $path } catch { "" }) {
    $new | save --force $"($path).new"
    mv --force $"($path).new" $path
  }
}

def typed [text: string] { $text !~ "['\\x00-\\x1f]" }

def line [record] {
  let words = $record.command
  if ($words.0 !~ '^[A-Za-z0-9_./-]+$') or ($words | any {|w| not (typed $w) }) { return null }
  let dir = if $record.cwd != null and (typed $record.cwd) { [$"cd '($record.cwd)';"] } else { [] }
  [...$dir $words.0 ...($words | skip 1 | each {|w| $"'($w)'" })] | str join " "
}

def idle [block: string] {
  for _ in 1..60 {
    let shell = try {
      let p = rex block call -s $block -b $block process | from json
      ($p.foreground.pid == $p.child.pid) and (rex capture -s $block -b $block --trim | str trim | is-not-empty)
    } catch { false }
    if $shell { return true }
    sleep 1sec
  }
  false
}

def restore [] {
  let path = $env.STATE_DIRECTORY | path join $file
  if not ($path | path exists) { return }
  open $path | par-each {|record|
    let text = line $record
    if $text != null and (idle $record.block) {
      rex send -s $record.block -b $record.block $text
      rex send-key -s $record.block -b $record.block enter
    }
  }
  | ignore
}

def "main save" [] { save-records }

def main [] {
  restore
  loop {
    try { save-records }
    sleep 30sec
  }
}
