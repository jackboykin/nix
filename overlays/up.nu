#!/usr/bin/env nu

const here = path self .

def sri [algo: string]: string -> string {
  $"($algo)-($in | decode hex | encode base64)"
}

def fetch [url: string] {
  let auth = if ($url | str starts-with "https://api.github.com/") and ($env.GH_TOKEN? | is-not-empty) { [-H $"Authorization: Bearer ($env.GH_TOKEN)"] } else { [] }
  curl -sSfL --connect-timeout 10 --speed-time 15 --speed-limit 1 --retry 2 --retry-all-errors ...$auth $url
}

def --wrapped hush [cmd: string, ...args]: any -> string {
  let r = $in | ^$cmd ...$args | complete
  if $r.exit_code != 0 { error make -u {msg: $"($cmd): ($r.stderr | str trim)"} }
  $r.stdout
}

def prefetch [url: string, algo: string, old]: nothing -> string {
  if $url == $old.url? { return $old.hash }
  hush nix store prefetch-file --option stalled-download-timeout 15 --option filetransfer-retry-attempts 2 --json --hash-type $algo $url | from json | get hash
}

def gh-release [repo: string, --pre]: nothing -> record {
  fetch $"https://api.github.com/repos/($repo)/releases?per_page=10" | from json | where prerelease == $pre and draft == false | sort-by --natural tag_name | last
}

def gh-digest [repo: string, asset: string, --pre]: nothing -> record {
  let r = gh-release $repo --pre=$pre
  let a = $r.assets | where name =~ $"^($asset)$" | insert v {|a| $a.name | parse -r $asset | get 0?.v? | default ($r.tag_name | str replace -r '^\D+' "") } | sort-by --natural v | last
  {
    version: $a.v
    url: $a.browser_download_url
    hash: ($a.digest | str replace "sha256:" "" | sri sha256)
  }
}

def agy [] {
  let base = "https://storage.googleapis.com/antigravity-public/antigravity-cli"
  let version = fetch $"($base)/latest" | str trim
  let m = fetch $"($base)/($version)/manifest.json" | from json
  if $m.version != $version { error make -u {msg: $"manifest is for ($m.version)"} }
  {
    version: $version
    url: $m.platforms.darwin-arm.url
    hash: ($m.platforms.darwin-arm.sha512 | sri sha512)
  }
}

def bramble [old] {
  let m = fetch https://bramble.sh/desktop/latest.json | from json
  let p = $m.platforms.darwin-aarch64
  {
    version: $m.version
    url: $p.url
    hash: (prefetch $p.url sha256 $old)
  }
}

def claude-code [] {
  let base = "https://downloads.claude.ai/claude-code-releases"
  let next = fetch https://registry.npmjs.org/@anthropic-ai/claude-code-darwin-arm64/next | from json | get version
  let version = [$next (fetch $"($base)/latest" | str trim)] | sort --natural | last
  let manifest = fetch $"($base)/($version)/manifest.json" | from json
  {
    version: $version
    url: $"($base)/($version)/darwin-arm64/claude"
    hash: ($manifest.platforms.darwin-arm64.checksum | sri sha256)
  }
}

def appcast [url: string]: nothing -> table {
  let items = fetch $url | from xml | get content | where tag == channel | first | get content | where tag == item
  $items | each {|i|
    let text = {|tag| $i.content | where tag == $tag | first | get content.0.content }
    {
      version: (do $text shortVersionString)
      build: (do $text version)
      enclosure: ($i.content | where tag == enclosure | first | get attributes)
    }
  }
}

def appcast-pin [r: record, old]: nothing -> record {
  {
    version: $r.version
    url: $r.enclosure.url
    hash: (prefetch $r.enclosure.url sha256 $old)
  }
}

def ghostty [old] {
  let r = appcast https://release.files.ghostty.org/appcast.xml | where version =~ '^\d+\.\d+\.\d+$' | sort-by --natural version | last
  appcast-pin $r $old
}

def rex-app [old] {
  let r = appcast https://blob.superlogical.com/public/rex-app/snapshot/appcast.xml | sort-by --natural build | last
  appcast-pin ($r | update version $"($r.version)-($r.build)") $old
}

def tailscale [old] {
  let m = fetch "https://pkgs.tailscale.com/stable/?mode=json" | from json
  let url = $"https://pkgs.tailscale.com/stable/($m.MacZips.universal)"
  {
    version: $m.MacZipsVersion
    url: $url
    hash: (prefetch $url sha256 $old)
  }
}

def first-ok [body: closure]: list -> any {
  for x in $in { try { return (do $body $x) } }
  error make -u {msg: "every source failed"}
}

def zigpin [m: record, old, hosts: list<string> = []]: nothing -> record {
  let url = $m | get aarch64-macos.tarball
  if $url == $old.url? { return $old }
  let mirrors = $hosts | each {|h| $"($h)/($url | path basename)" } | par-each {|u|
    let r = ^curl -sS -r 0-1048575 -m 2 -o /dev/null -w '%{http_code} %{speed_download}' $u | complete
    let m = $r.stdout | parse '{code} {speed}' | first
    if $r.exit_code in [0 28] and $m.code starts-with "2" { {u: $u, speed: ($m.speed | into float)} }
  } | sort-by -r speed | first 3 | get u
  {
    version: $m.version
    url: $url
    mirrors: $mirrors
    hash: ($mirrors | append $url | first-ok {|u| prefetch $u sha256 {} })
  }
}

def zig-index [] {
  let index = fetch https://ziglang.org/download/index.json | from json
  let stable = $index | reject master | columns | sort -n | last
  let hosts = fetch https://ziglang.org/download/community-mirrors.txt | lines | where $it != ""
  {stable: ($index | get $stable), nightly: $index.master, hosts: $hosts}
}

def zls [zig_version: string, old] {
  let v = $zig_version | url encode
  let m = fetch $"https://releases.zigtools.org/v1/zls/select-version?zig_version=($v)&compatibility=full" | from json
  if "message" in $m {
    print -e $"(ansi yellow)  zls: ($m.message)(ansi reset)"
    return $old
  }
  zigpin $m $old
}

def line [name: string, width: int, was, now: record]: nothing -> string {
  let n = $name | fill -w $width
  if $now == $was {
    $"(ansi dark_gray)  ($n)  ($now.version)(ansi reset)"
  } else {
    $"  (ansi cyan)($n)(ansi reset)  ($was.version? | default new) (ansi green)→ ($now.version)(ansi reset)"
  }
}

def fetch-all [old: record, pins: record]: nothing -> record {
  let width = $pins | columns | each { str length } | math max
  $pins | transpose name fetch | par-each --keep-order {|p|
    let v = try { do $p.fetch } catch {|e| error make -u {msg: $"($p.name): ($e.msg)"} }
    print (line $p.name $width ($old | get -o $p.name) $v)
    {$p.name: $v}
  } | into record
}

def main [] {
  let path = $here | path join pins.json
  let old = if ($path | path exists) { open $path } else { {} }
  let z = zig-index
  $env.GH_TOKEN = try { open --raw /run/secrets/octocat | parse -r 'github\.com=(?<t>\S+)' | get 0.t } catch { "" }
  let new = fetch-all $old {
    agy: {|| agy}
    bramble: {|| bramble ($old | get -o bramble)}
    bun: {|| gh-digest oven-sh/bun 'bun-darwin-aarch64\.zip'}
    claude-code: {|| claude-code}
    ghostty: {|| ghostty ($old | get -o ghostty)}
    python: {|| gh-digest astral-sh/python-build-standalone 'cpython-(?<v>\d+\.\d+\.\d+)\+\d+-aarch64-apple-darwin-install_only_stripped\.tar\.gz'}
    rex-app: {|| rex-app ($old | get -o rex-app)}
    rustnet: {|| gh-digest domcyrus/rustnet 'rustnet-v(?<v>[\d.]+)-aarch64-apple-darwin\.tar\.gz'}
    tailscale: {|| tailscale ($old | get -o tailscale)}
    uv: {|| gh-digest astral-sh/uv 'uv-aarch64-apple-darwin\.tar\.gz'}
    zed: {|| gh-digest --pre zed-industries/zed 'Zed-aarch64\.dmg'}
    zig: {|| zigpin $z.stable ($old | get -o zig) $z.hosts}
    zig-nightly: {|| zigpin $z.nightly ($old | get -o zig-nightly) $z.hosts}
    zls: {|| zls $z.stable.version ($old | get -o zls)}
  }
  $new | to json | $"($in)\n" | save -f $path
}
