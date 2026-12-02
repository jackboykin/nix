#!/usr/bin/env nu

const here = path self .

def sri [algo: string]: string -> string {
  $"($algo)-($in | decode hex | encode base64)"
}

def fetch [url: string] {
  let auth = if ($url | str starts-with "https://api.github.com/") and ($env.GH_TOKEN? | is-not-empty) { [-H $"Authorization: Bearer ($env.GH_TOKEN)"] } else { [] }
  curl -sSfL --connect-timeout 10 --speed-time 15 --speed-limit 1 --retry 2 --retry-all-errors ...$auth $url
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

def key [name: string]: nothing -> string {
  $here | path join keys $name
}

def pgp [signer: string, sig: string]: any -> nothing {
  $in | hush sqop verify $sig (key $"($signer).asc") | ignore
}

def inline [signer: string]: any -> string {
  $in | hush sqop inline-verify (key $"($signer).asc")
}

def detached [signer: string, file: string, sig: string] {
  scratch {|s|
    fetch $sig | save -f $s
    open --raw $file | pgp $signer $s
  }
}

def minisigned [signer: string, url: string, file: string] {
  let comment = scratch {|s|
    fetch $"($url).minisig" | save -f $s
    hush minisign -V -Q -p (key $"($signer).pub") -m $file -x $s
  }
  let name = $comment | parse -r 'file:(?<name>[^\t\n]+)' | get 0?.name
  if $name != ($url | path basename) { error make -u {msg: $"signature is for ($name)"} }
}

def sparkle [signer: string, sig: string, file: string] {
  scratch {|s|
    $sig | decode base64 | save -f $s
    hush openssl pkeyutl -verify -pubin -inkey (key $"($signer).pem") -rawin -in $file -sigfile $s | ignore
  }
}

def tauri [signer: string, sig: binary, url: string, version: string, file: string] {
  let comment = scratch {|s|
    $sig | save -f $s
    hush minisign -V -Q -p (key $"($signer).pub") -m $file -x $s
  }
  let c = $comment | parse -r 'file:(?<name>[^\t\n]+)\tversion:(?<version>[^\t\n]+)' | get 0?
  if $c.name? != ($url | path basename) or $c.version? != $version {
    error make -u {msg: $"signature is for ($c.name?) ($c.version?)"}
  }
}

def ed25519-keys [bundle: string]: nothing -> list<binary> {
  $bundle | parse -r '-----BEGIN [A-Z ]+-----\s*(?<b64>[A-Za-z0-9+/=\s]+?)\s*-----END' | get b64 | each { str replace -a -r '\s' '' | decode base64 }
}

def ed25519-any [keys: list<binary>, msg: binary, sig: binary] {
  let ok = scratch --dir {|d|
    $msg | save -f $"($d)/msg"
    $sig | save -f $"($d)/sig"
    $keys | any {|k|
      0x[302a300506032b6570032100] | bytes add --end $k | save -f $"($d)/key.der"
      (^openssl pkeyutl -verify -pubin -inkey $"($d)/key.der" -keyform DER -rawin -in $"($d)/msg" -sigfile $"($d)/sig" | complete).exit_code == 0
    }
  }
  if not $ok { error make -u {msg: "no trusted key made this signature"} }
}

def distsign [url: string, file: string] {
  let bundle = (fetch https://pkgs.tailscale.com/distsign.pub | into binary)
  let sig = (fetch https://pkgs.tailscale.com/distsign.pub.sig | into binary)
  ed25519-any (ed25519-keys (open --raw (key tailscale-roots.pem))) $bundle $sig
  let hash = hush openssl dgst -blake2s256 -r $file | split row " " | first | decode hex
  let msg = $hash | bytes add --end (ls $file | first | get size | into int | into binary)
  let file_sig = (fetch $"($url).sig" | into binary)
  ed25519-any (ed25519-keys ($bundle | decode utf-8)) $msg $file_sig
}

def signed [url: string, algo: string, old, check: closure]: nothing -> string {
  if $url == $old.url? { return $old.hash }
  let f = hush nix store prefetch-file --option stalled-download-timeout 15 --option filetransfer-retry-attempts 2 --json --hash-type $algo $url | from json
  do $check $f.storePath
  $f.hash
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
    hash: (signed $p.url sha256 $old {|f| tauri bramble ($p.signature | decode base64) $p.url $m.version $f })
  }
}

def bun [] {
  let r = gh-release oven-sh/bun
  let base = $"https://github.com/oven-sh/bun/releases/download/($r.tag_name)"
  let file = "bun-darwin-aarch64.zip"
  let sums = fetch $"($base)/SHASUMS256.txt.asc" | inline bun
  {
    version: ($r.tag_name | str replace -r '^\D+' "")
    url: $"($base)/($file)"
    hash: ($sums | lines | parse "{sha}  {name}" | where name == $file | first | get sha | sri sha256)
  }
}

def claude-code [] {
  let base = "https://downloads.claude.ai/claude-code-releases"
  let next = fetch https://registry.npmjs.org/@anthropic-ai/claude-code-darwin-arm64/next | from json | get version
  let version = [$next (fetch $"($base)/latest" | str trim)] | sort --natural | last
  let manifest = scratch {|m|
    fetch $"($base)/($version)/manifest.json" | save -f $m
    detached anthropic $m $"($base)/($version)/manifest.json.sig"
    open --raw $m | from json
  }
  if $manifest.version != $version { error make -u {msg: $"manifest is for ($manifest.version)"} }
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

def sparkled [signer: string, r: record, old]: nothing -> record {
  let url = $r.enclosure.url
  {
    version: $r.version
    url: $url
    hash: (signed $url sha256 $old {|f| sparkle $signer $r.enclosure.edSignature $f })
  }
}

def ghostty [old] {
  let r = appcast https://release.files.ghostty.org/appcast.xml | where version =~ '^\d+\.\d+\.\d+$' | sort-by --natural version | last
  sparkled ghostty $r $old
}

def rex-app [old] {
  let r = appcast https://blob.superlogical.com/public/rex-app/snapshot/appcast.xml | sort-by --natural build | last
  sparkled rex-app ($r | update version $"($r.version)-($r.build)") $old
}

def tailscale [old] {
  let m = fetch "https://pkgs.tailscale.com/stable/?mode=json" | from json
  let url = $"https://pkgs.tailscale.com/stable/($m.MacZips.universal)"
  {
    version: $m.MacZipsVersion
    url: $url
    hash: (signed $url sha256 $old {|f| distsign $url $f })
  }
}

def first-ok [body: closure]: list -> any {
  for x in $in { try { return (do $body $x) } }
  error make -u {msg: "every source failed"}
}

def zigpin [m: record, signer: string, old, hosts: list<string> = []]: nothing -> record {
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
    hash: ($mirrors | append $url | first-ok {|u| signed $u sha256 {} {|f| minisigned $signer $u $f } })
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
  zigpin $m zls $old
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
  $env.GH_TOKEN = try { hush gh auth token | str trim } catch { "" }
  let new = fetch-all $old {
    agy: {|| agy}
    bramble: {|| bramble ($old | get -o bramble)}
    bun: {|| bun}
    claude-code: {|| claude-code}
    ghostty: {|| ghostty ($old | get -o ghostty)}
    python: {|| gh-digest astral-sh/python-build-standalone 'cpython-(?<v>\d+\.\d+\.\d+)\+\d+-aarch64-apple-darwin-install_only_stripped\.tar\.gz'}
    rex-app: {|| rex-app ($old | get -o rex-app)}
    rustnet: {|| gh-digest domcyrus/rustnet 'rustnet-v(?<v>[\d.]+)-aarch64-apple-darwin\.tar\.gz'}
    tailscale: {|| tailscale ($old | get -o tailscale)}
    uv: {|| gh-digest astral-sh/uv 'uv-aarch64-apple-darwin\.tar\.gz'}
    zed: {|| gh-digest --pre zed-industries/zed 'Zed-aarch64\.dmg'}
    zig: {|| zigpin $z.stable zig ($old | get -o zig) $z.hosts}
    zig-nightly: {|| zigpin $z.nightly zig ($old | get -o zig-nightly) $z.hosts}
    zls: {|| zls $z.stable.version ($old | get -o zls)}
  }
  $new | to json | $"($in)\n" | save -f $path
}
