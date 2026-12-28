#!/usr/bin/env nu

const here = path self .

def main [...names: string, --all] {
  let path = $here | path join pins.json
  let old = open $path | values | reduce {|section, all| $all | merge $section }
  let pins = plan (open ($here | path join pins.nuon))
  let kept = $pins.name | where $it in $old | length
  let names = $names | each {|n| if $n in [zig zls] { [zig zls] } else { [$n] } } | flatten | uniq
  $names | where $it not-in $pins.name | refuse "no pin named"

  let todo = $pins | where {|p|
    $all or $p.name not-in $old or $p.name in $names or (($names | is-empty) and not $p.held)
  }
  $env.GIT_TERMINAL_PROMPT = "0"
  $env.GH_TOKEN = try { gh auth token | str trim } catch { "" }

  let width = $todo | get name | each { str length } | append 0 | math max
  let new = $todo | par-each --keep-order {|p|
    let was = $old | get -o $p.name
    try {
      let now = do $p.fetch $was
      print (line $p.name $width $was $now)
      {$p.name: $now}
    } catch {|err|
      print -e $"(ansi red)  ($p.name | fill -w $width)  ($err.msg)(ansi reset)"
    }
  } | into record
  let lock = $old | merge $new

  let next = $pins | select section name | group-by section
  | items {|section, group| {$section: ($lock | select ...($group.name | where $it in $lock | sort))} } | into record
  if ($next | values | each { columns } | flatten | length) < $kept { error make -u {msg: "interrupted, pins.json left alone"} }
  $next | to json | $"($in)\n" | save -f $path
}

def "main check" [] {
  plan (open ($here | path join pins.nuon)) | ignore
}

def plan [spec: record]: nothing -> table {
  $spec | only [held flakes sources packages] "pins.nuon"
  $spec.sources | only [head tag] "sources"
  $spec.packages | only [github-release github-prerelease github-tag index kernel-org npm script] "packages"
  let flakes = $spec.flakes | items {|name, ref| {section: flakes, name: $name, fetch: {|old| input $ref $old }} }
  let sources = [
    ...($spec.sources.head | items {|name, ref| {section: sources, name: $name, fetch: {|old| input $ref $old }} })
    ...($spec.sources.tag | items {|name, ref| {section: sources, name: $name, fetch: {|old| input (at-tag $ref) $old }} })
  ]
  let p = $spec.packages
  let release = $p.github-release | items {|name, s|
    let repo = $s.repo
    let assets = $s.assets
    {section: packages, name: $name, fetch: {|old| gh-digest $repo $assets }}
  }
  let prerelease = $p.github-prerelease | items {|name, s|
    let repo = $s.repo
    let assets = $s.assets
    {section: packages, name: $name, fetch: {|old| gh-digest --pre $repo $assets }}
  }
  let tag = $p.github-tag | items {|name, s|
    let repo = $s.repo
    let signer = require-key $name $s.signer
    {section: packages, name: $name, fetch: {|old| gh-tag $repo $signer $old }}
  }
  let index = $p.index | items {|name, s|
    let url = $s.url
    let file = $s.file
    let signer = if "signer" in $s { require-key $name $s.signer }
    {section: packages, name: $name, fetch: {|old| from-index $url $file $old $signer }}
  }
  let kernel = $p.kernel-org | items {|name, s|
    let repo = $s.repo
    let signer = require-key $name $s.signer
    let url = $s.url
    let prefix = $s.prefix? | default ""
    {section: packages, name: $name, fetch: {|old| kernel-org $repo $signer $url --prefix $prefix }}
  }
  let npm_pins = $p.npm | items {|name, s|
    let tag = $s.tag
    let names = $s.names
    {section: packages, name: $name, fetch: {|old| npm $tag $names }}
  }
  let fns = scripts
  $p.script | where $it not-in $fns | refuse "unknown script:"
  $fns | columns | where $it not-in $p.script | refuse "unlisted script:"
  let custom = $p.script | each {|name| {section: packages, name: $name, fetch: ($fns | get $name)} }

  let pins = $flakes ++ $sources ++ $release ++ $prerelease ++ $tag ++ $index ++ $kernel ++ $npm_pins ++ $custom | insert held {|pin| $pin.name in $spec.held }
  $pins.name | uniq -d | refuse "pinned twice:"
  $spec.held | where $it not-in $pins.name | refuse "held but not pinned:"
  $pins
}

def require-key [name: string, signer: string]: nothing -> string {
  if not (key $"($signer).asc" | path exists) { error make -u {msg: $"($name): missing keys/($signer).asc"} }
  $signer
}

def only [known: list<string>, what: string]: record -> nothing {
  $in | columns | where $it not-in $known | refuse $"($what) has no group named"
}

def refuse [what: string]: list<string> -> nothing {
  if ($in | is-not-empty) { error make -u {msg: $"($what) ($in | str join ', ')"} }
}

def line [name: string, width: int, was, now: record]: nothing -> string {
  let n = $name | fill -w $width
  if $now == $was {
    $"(ansi dark_gray)  ($n)  ($now | version)(ansi reset)"
  } else {
    $"  (ansi cyan)($n)(ansi reset)  ($was | version) (ansi green)→ ($now | version)(ansi reset)"
  }
}

def version []: any -> string {
  let pin = $in
  if $pin == null {
    "new"
  } else if "version" in $pin {
    $pin.version
  } else if "rev" in $pin {
    $pin.rev | str substring 0..<7
  } else if "type" in $pin {
    $pin.url | path basename
  } else {
    $pin | values | get version | uniq | str join " "
  }
}

def scripts []: nothing -> record {
  {
    agy: {|old|
      let base = "https://storage.googleapis.com/antigravity-public/antigravity-cli"
      let version = fetch $"($base)/latest" | str trim
      let m = fetch $"($base)/($version)/manifest.json" | from json
      if $m.version != $version { error make -u {msg: $"manifest is for ($m.version)"} }
      systems {x86_64-linux: "linux-x64-musl", aarch64-darwin: "darwin-arm"} {|name|
        let p = $m.platforms | get $name
        {version: $version, url: $p.url, hash: ($p.sha512 | sri sha512)}
      }
    }
    claude-code: {|old|
      let base = "https://downloads.claude.ai/claude-code-releases"
      let next = fetch https://registry.npmjs.org/@anthropic-ai/claude-code/next | from json | get version
      let version = [$next (fetch $"($base)/latest" | str trim)] | sort --natural | last
      let manifest = fetch $"($base)/($version)/manifest.json" | from json
      systems {x86_64-linux: "linux-x64", aarch64-darwin: "darwin-arm64"} {|name|
        {
          version: $version
          url: $"($base)/($version)/($name)/claude"
          hash: ($manifest.platforms | get $name | get checksum | sri sha256)
        }
      }
    }
    discord-phoenix: {|old|
      let m = fetch "https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=x64&channel=canary" | from json | get full
      {version: ($m.host_version | str join "."), url: $m.url, hash: ($m.package_sha256 | sri sha256)}
    }
    firefox: {|old|
      let root = "https://archive.mozilla.org/pub/firefox/nightly"
      let version = fetch https://product-details.mozilla.org/1.0/firefox_versions.json | from json | get FIREFOX_NIGHTLY
      let stem = $"firefox-($version).en-US.linux-x86_64"
      let stamp = fetch $"($root)/latest-mozilla-central/($stem).json" | from json | get buildid | into datetime -f "%Y%m%d%H%M%S" | format date "%Y/%m/%Y-%m-%d-%H-%M-%S"
      let url = $"($root)/($stamp)-mozilla-central/($stem).tar.xz"
      tarball $version $url $old --algo sha512 {|f| detached mozilla $f $"($url).asc" }
    }
    libghostty-vt: {|old|
      let version = git-tags https://github.com/ghostty-org/ghostty "vt-*" | where name =~ '^vt-[\d.]+$' | get name | str replace "vt-" "" | sort --natural | last
      let root = $"https://release.files.ghostty.org/libghostty-vt/($version)"
      let sums = fetch $"($root)/SHA256SUMS" | lines | parse "{hash}  {file}"
      let pin = {|file| {url: $"($root)/($file)", hash: ($sums | where file == $file | first | get hash | sri sha256)} }
      {version: $version, ...(do $pin $"libghostty-vt-($version).tar.gz"), deps: (do $pin $"libghostty-vt-($version)-deps.tar.gz")}
    }
    zig: {|old| zig stable $old }
    zig-nightly: {|old| zig nightly $old }
    zls: {|old|
      let v = zig-index | get stable.version | url encode
      let m = fetch $"https://releases.zigtools.org/v1/zls/select-version?zig_version=($v)&compatibility=full" | from json
      if "message" in $m { error make -u {msg: $m.message} }
      zigpin $m $old
    }
  }
}

def from-index [base: string, pattern: string, old, signer?]: nothing -> record {
  let m = fetch $"($base)/" | parse -r $"\(?<f>($pattern)\)" | uniq | sort-by --natural v | last
  let url = $"($base)/($m.f)"
  let check = if $signer != null { {|f| detached $signer $f $"($url).sig" } }
  tarball $m.v $url $old $check
}

def npm [tag: string, names: record]: nothing -> record {
  systems $names {|name|
    let m = fetch $"https://registry.npmjs.org/($name)/($tag)" | from json
    {version: $m.version, url: $m.dist.tarball, hash: $m.dist.integrity}
  }
}

def kernel-org [repo: string, signer: string, template: string, --prefix: string = ""]: nothing -> record {
  let url = $"https://git.kernel.org/pub/scm/linux/kernel/git/($repo).git"
  let refs = git-tags --peeled $url $"($prefix)*" | where name !~ '-rc'
  let tag = $refs | where name !~ '\^\{\}$' | first
  let commit = $refs | where name == $"($tag.name)^{}" | first | get sha
  let hint = fetch $"($url)/commit/?id=($commit)" | parse -r "<th>tree</th><td[^>]*><a[^>]*>(?<sha>[0-9a-f]{40})" | first | get sha
  let request = [
    (pkt "command=fetch") "0001" (pkt "deepen 1\n") (pkt "no-progress\n")
    (pkt $"want ($tag.sha)\n") (pkt $"have ($hint)\n") (pkt "done\n") "0000"
  ]
  let pack = $request | str join | ^curl -sSf --max-filesize 1M -H "Content-Type: application/x-git-upload-pack-request" -H "Git-Protocol: version=2" --data-binary @- $"($url)/git-upload-pack" | into binary | unband
  let tree = scratch --dir {|git|
    hush git init -q $git
    $pack | hush git -C $git index-pack --stdin
    let commit = signed-tag $git $tag.sha $tag.name $signer
    hush git -C $git cat-file commit $commit | lines | first | parse "tree {sha}" | get 0.sha
  }
  let version = $tag.name | str replace -r $"^($prefix)" ""
  {version: $version, url: ($template | str replace -a "{v}" $version), hash: ($tree | sri sha1)}
}

def zig [channel: string, old]: nothing -> record {
  let hosts = fetch https://ziglang.org/download/community-mirrors.txt | lines | where $it != ""
  zigpin (zig-index | get $channel) $old $hosts
}

def input [ref: string, old]: nothing -> record {
  let local = $ref | parse -r '^git\+file://(?<path>[^?]+)' | get 0?.path?
  if $local != null and not ($local | path exists) { return $old }
  let f = hush nix flake prefetch --refresh --json $ref | from json
  $f.locked | upsert narHash $f.hash
}

def at-tag [ref: string]: nothing -> string {
  let url = $ref | str replace -r '^github:([^/]+/[^/]+)$' 'https://github.com/$1' | str replace -r '^git\+([^?]+).*' '$1'
  let tag = git-tags $url | where name =~ '^\D*\d+(\.\d+)*$' | first | get name
  if ($ref | str starts-with "github:") { $"($ref)/($tag)" } else { $"($ref)(if '?' in $ref { '&' } else { '?' })ref=refs/tags/($tag)" }
}

def gh-tag [repo: string, signer: string, old]: nothing -> record {
  let url = $"https://github.com/($repo)"
  let tag = git-tags $url "v*" | where name =~ '^v[\d.]+$' | first
  let rev = scratch --dir {|git|
    hush git init -q $git
    hush git -C $git fetch -q --depth=1 --filter=tree:0 $url $tag.sha
    signed-tag $git $tag.sha $tag.name $signer
  }
  let hash = if $rev == $old.rev? and ($old.hash? | is-not-empty) { $old.hash } else {
    hush nix flake prefetch --json $"git+($url)?ref=refs/tags/($tag.name)&rev=($rev)&shallow=1" | from json | get hash
  }
  {version: ($tag.name | str substring 1..), url: $url, rev: $rev, hash: $hash}
}

def gh-digest [repo: string, assets, --pre]: nothing -> record {
  let r = fetch $"https://api.github.com/repos/($repo)/releases?per_page=10" | from json | where prerelease == $pre and draft == false | sort-by --natural tag_name | last
  let pick = {|pattern|
    let found = $r.assets | where name =~ $"^($pattern)$"
    if ($found | is-empty) { error make -u {msg: $"($r.tag_name) has no asset matching ($pattern)"} }
    let a = $found
      | insert v {|a| $a.name | parse -r $pattern | get 0?.v? | default ($r.tag_name | str replace -r '^\D+' "") }
      | sort-by --natural v | last
    {version: $a.v, url: $a.browser_download_url, hash: ($a.digest | str replace "sha256:" "" | sri sha256)}
  }
  if ($assets | describe) == "string" { do $pick $assets } else { systems $assets $pick }
}

def zig-index []: nothing -> record {
  let index = fetch https://ziglang.org/download/index.json | from json
  {stable: ($index | get ($index | reject master | columns | sort -n | last)), nightly: $index.master}
}

def fastest-mirrors [url: string, hosts: list<string>]: nothing -> list<string> {
  $hosts
  | each {|h| $"($h)/($url | path basename)" }
  | par-each {|u|
      let r = ^curl -sS -r 0-1048575 -m 2 -o /dev/null -w '%{http_code} %{speed_download}' $u | complete
      let m = $r.stdout | parse '{code} {speed}' | first
      if $r.exit_code in [0 28] and $m.code starts-with "2" { {u: $u, speed: ($m.speed | into float)} }
    }
  | sort-by -r speed
  | first 3
  | get u
}

def zigpin [m: record, old, hosts: list<string> = []]: nothing -> record {
  systems {x86_64-linux: "x86_64-linux", aarch64-darwin: "aarch64-macos"} {|target|
    let url = $m | get $target | get tarball
    let was = $old | default {} | values | where {|p| $p.url? == $url }
    if ($was | is-not-empty) { $was | first } else {
      let mirrors = fastest-mirrors $url $hosts
      {
        version: $m.version
        url: $url
        mirrors: $mirrors
        hash: ($mirrors | append $url | first-ok {|u| prefetch $u sha256 {} })
      }
    }
  }
}

def tarball [version: string, url: string, old, --algo: string = "sha256", check?: closure]: nothing -> record {
  {version: $version, url: $url, hash: (prefetch $url $algo $old $check)}
}

def prefetch [url: string, algo: string, old, check?: closure]: nothing -> string {
  if $url == $old.url? { return $old.hash }
  let f = hush nix store prefetch-file --option stalled-download-timeout 15 --option filetransfer-retry-attempts 2 --json --hash-type $algo $url | from json
  if $check != null { do $check $f.storePath }
  $f.hash
}

def systems [names: record, pin: closure]: nothing -> record {
  $names | items {|system, name| {$system: (do $pin $name)} } | into record
}

def first-ok [body: closure]: list -> any {
  for x in $in { try { return (do $body $x) } }
  error make -u {msg: "every source failed"}
}

def git-tags [url: string, pattern: string = "*", --peeled]: nothing -> table {
  let flags = if $peeled { [] } else { [--refs] }
  hush git ls-remote --tags ...$flags --sort=-v:refname $url $pattern | lines | parse "{sha}\trefs/tags/{name}"
}

def signed-tag [git: string, sha: string, name: string, signer: string]: nothing -> string {
  let marker = "-----BEGIN PGP SIGNATURE-----"
  let parts = hush git -C $git cat-file tag $sha | split row $marker
  if ($parts | length) != 2 { error make -u {msg: $"($name) is not signed"} }
  $"($marker)($parts.1)" | save -f $"($git)/sig"
  $parts.0 | pgp $signer $"($git)/sig"
  let head = $parts.0 | lines | take until { is-empty } | parse "{k} {v}" | transpose -rd
  if $head.tag != $name or $head.type != commit { error make -u {msg: $"($name): signed tag names ($head.type) ($head.tag)"} }
  $head.object
}

def pkt [line: string]: nothing -> string {
  let n = ($line | str length) + 4 | format number | get lowerhex | str substring 2..
  $"($n | fill -a right -c '0' -w 4)($line)"
}

def unband []: binary -> binary {
  mut rest = $in
  mut pack = 0x[]
  while ($rest | bytes length) >= 4 {
    let n = $rest | bytes at 0..<4 | decode | into int --radix 16
    let line = if $n > 4 { $rest | bytes at 4..<$n } else { 0x[] }
    $rest = $rest | bytes at ([$n 4] | math max)..
    if ($line | bytes starts-with 0x[01]) { $pack = $pack | bytes add --end ($line | bytes at 1..) }
    if ($line | bytes starts-with 0x[03]) { error make -u {msg: ($line | bytes at 1.. | decode)} }
  }
  $pack
}

def detached [signer: string, file: string, sig: string] {
  scratch {|s|
    fetch $sig | save -f $s
    open --raw $file | pgp $signer $s
  }
}

def pgp [signer: string, sig: string]: any -> nothing {
  $in | hush sqop verify $sig (key $"($signer).asc") | ignore
}

def key [name: string]: nothing -> string {
  $here | path join keys $name
}

def fetch [url: string] {
  let auth = if ($url | str starts-with "https://api.github.com/") and ($env.GH_TOKEN? | is-not-empty) { [-H $"Authorization: Bearer ($env.GH_TOKEN)"] } else { [] }
  hush curl -sSfL --connect-timeout 10 --speed-time 15 --speed-limit 1 --retry 2 --retry-all-errors ...$auth $url
}

def scratch [body: closure, --dir] {
  let p = if $dir { mktemp -d } else { mktemp -t }
  let r = try { do $body $p } catch {|e| rm -rf $p; error make -u {msg: $e.msg} }
  rm -rf $p
  $r
}

def --wrapped hush [cmd: string, ...args]: any -> string {
  let r = $in | ^$cmd ...$args | complete
  if $r.exit_code != 0 { error make -u {msg: $"($cmd): ($r.stderr | str trim)"} }
  $r.stdout
}

def sri [algo: string]: string -> string {
  $"($algo)-($in | decode hex | encode base64)"
}
