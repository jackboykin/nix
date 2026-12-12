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

def detached [signer: string, file: string, sig: string] {
  scratch {|s|
    fetch $sig | save -f $s
    open --raw $file | pgp $signer $s
  }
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

def korg [repo: string, signer: string, --prefix: string = ""]: nothing -> record {
  let url = $"https://git.kernel.org/pub/scm/linux/kernel/git/($repo).git"
  let refs = hush git ls-remote --tags --sort=-v:refname $url $"($prefix)*" | lines | parse "{sha}\trefs/tags/{name}" | where name !~ '-rc'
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
  {version: ($tag.name | str replace -r $"^($prefix)" ""), hash: ($tree | sri sha1)}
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

def npm [name: string, tag: string]: nothing -> record {
  let m = fetch $"https://registry.npmjs.org/($name)/($tag)" | from json
  {version: $m.version, url: $m.dist.tarball, hash: $m.dist.integrity}
}

def gh-tag [repo: string, signer: string, old]: nothing -> record {
  let url = $"https://github.com/($repo)"
  let tag = hush git ls-remote --tags --refs --sort=-v:refname $url "v*" | lines | parse "{sha}\trefs/tags/{name}" | where name =~ '^v[\d.]+$' | first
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

def agy [] {
  let base = "https://storage.googleapis.com/antigravity-public/antigravity-cli"
  let version = fetch $"($base)/latest" | str trim
  let m = fetch $"($base)/($version)/manifest.json" | from json
  if $m.version != $version { error make -u {msg: $"manifest is for ($m.version)"} }
  systems {x86_64-linux: "linux-x64-musl", aarch64-darwin: "darwin-arm"} {|name|
    let p = $m.platforms | get $name
    {version: $version, url: $p.url, hash: ($p.sha512 | sri sha512)}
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
  let next = fetch https://registry.npmjs.org/@anthropic-ai/claude-code-linux-x64/next | from json | get version
  let version = [$next (fetch $"($base)/latest" | str trim)] | sort --natural | last
  let manifest = fetch $"($base)/($version)/manifest.json" | from json
  systems {x86_64-linux: "linux-x64", aarch64-darwin: "darwin-arm64"} {|name|
    {version: $version, url: $"($base)/($version)/($name)/claude", hash: ($manifest.platforms | get $name | get checksum | sri sha256)}
  }
}

def discord-phoenix [] {
  let m = fetch "https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=x64&channel=development" | from json | get full
  {version: ($m.host_version | str join "."), url: $m.url, hash: ($m.package_sha256 | sri sha256)}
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

def libghostty-vt [] {
  let version = hush git ls-remote --tags --refs https://github.com/ghostty-org/ghostty "vt-*" | lines | parse "{sha}\trefs/tags/vt-{v}" | where v =~ '^[\d.]+$' | get v | sort --natural | last
  let root = $"https://release.files.ghostty.org/libghostty-vt/($version)"
  let sums = fetch $"($root)/SHA256SUMS" | lines | parse "{hash}  {file}"
  let pin = {|file| {url: $"($root)/($file)", hash: ($sums | where file == $file | first | get hash | sri sha256)} }
  {version: $version, ...(do $pin $"libghostty-vt-($version).tar.gz"), deps: (do $pin $"libghostty-vt-($version)-deps.tar.gz")}
}

def firefox [old] {
  let root = "https://archive.mozilla.org/pub/firefox/nightly"
  let version = fetch https://product-details.mozilla.org/1.0/firefox_versions.json | from json | get FIREFOX_NIGHTLY
  let stem = $"firefox-($version).en-US.linux-x86_64"
  let stamp = fetch $"($root)/latest-mozilla-central/($stem).json" | from json | get buildid | into datetime -f "%Y%m%d%H%M%S" | format date "%Y/%m/%Y-%m-%d-%H-%M-%S"
  let url = $"($root)/($stamp)-mozilla-central/($stem).tar.xz"
  {
    version: $version
    url: $url
    hash: (prefetch $url sha512 $old {|f| detached mozilla $f $"($url).asc" })
  }
}

def mesa [old] {
  let root = "https://archive.mesa3d.org"
  let version = fetch $"($root)/" | parse -r 'href="mesa-(?<v>\d+\.\d+\.\d+)\.tar\.xz"' | get v | sort --natural | last
  let url = $"($root)/mesa-($version).tar.xz"
  {
    version: $version
    url: $url
    hash: (prefetch $url sha256 $old {|f| detached mesa $f $"($url).sig" })
  }
}

def linux [] {
  let t = korg stable/linux linux --prefix v
  {
    version: $t.version
    url: $"https://git.kernel.org/stable/t/linux-($t.version).tar.gz"
    hash: $t.hash
  }
}

def linux-firmware [] {
  let t = korg firmware/linux-firmware jwboyer
  {
    version: $t.version
    url: $"https://gitlab.com/kernel-firmware/linux-firmware/-/archive/($t.version)/linux-firmware-($t.version).tar.gz"
    hash: $t.hash
  }
}

def rocm [old] {
  let base = "https://stable.repo.amd.com/rocm/core/tarball"
  let v = fetch $"($base)/" | parse -r 'therock-dist-linux-gfx120X-all-(?<v>[\d.]+)\.tar\.gz' | get v | uniq | sort --natural | last
  let url = $"($base)/therock-dist-linux-gfx120X-all-($v).tar.gz"
  {version: $v, url: $url, hash: (prefetch $url sha256 $old)}
}

def first-ok [body: closure]: list -> any {
  for x in $in { try { return (do $body $x) } }
  error make -u {msg: "every source failed"}
}

def zigpin [m: record, old, hosts: list<string> = []]: nothing -> record {
  systems {x86_64-linux: "x86_64-linux", aarch64-darwin: "aarch64-macos"} {|target|
    let url = $m | get $target | get tarball
    let was = $old | default {} | values | where {|p| $p.url? == $url }
    if ($was | is-not-empty) { $was | first } else {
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

def input [ref: string, old]: nothing -> record {
  let local = $ref | parse -r '^git\+file://(?<path>[^?]+)' | get 0?.path?
  if $local != null and not ($local | path exists) { return $old }
  let f = hush nix flake prefetch --json $ref | from json
  $f.locked | upsert narHash $f.hash
}

def version []: any -> string {
  let pin = $in
  if $pin == null { "new" } else if "version" in $pin { $pin.version } else if "rev" in $pin { $pin.rev | str substring 0..<7 } else if "type" in $pin { $pin.url | path basename } else { $pin | values | get version | uniq | str join " " }
}

def line [name: string, width: int, was, now: record]: nothing -> string {
  let n = $name | fill -w $width
  if $now == $was {
    $"(ansi dark_gray)  ($n)  ($now | version)(ansi reset)"
  } else {
    $"  (ansi cyan)($n)(ansi reset)  ($was | version) (ansi green)→ ($now | version)(ansi reset)"
  }
}

def fetch-all [old: record, pins: record, pick: closure]: nothing -> record {
  let todo = $pins | transpose name fetch | where {|p| do $pick $p.name }
  let width = $todo | get name | each { str length } | append 0 | math max
  let new = $todo | par-each --keep-order {|p|
    let v = try { do $p.fetch } catch {|e| error make -u {msg: $"($p.name): ($e.msg)"} }
    print (line $p.name $width ($old | get -o $p.name) $v)
    {$p.name: $v}
  } | into record
  $old | select -o ...($pins | columns) | merge $new
}

const held = [bcachefs ffmpeg lanzaboote libplacebo linux linux-firmware llvm mesa mpv nix-darwin nixpkgs rocm]

def main [...names: string, --all] {
  let path = $here | path join pins.json
  let pins = open $path
  let old = $pins.packages
  let pinned = $pins.flakes | merge $pins.sources | merge $old
  let names = $names | each {|n| if $n in [zig zls] { [zig zls] } else { [$n] } } | flatten
  let pick = {|n| $all or $n not-in $pinned or $n in $names or ($names | is-empty) and $n not-in $held }
  let flakes = {
    ago: "github:jackboykin/ago"
    bcachefs: "github:koverstreet/bcachefs-tools/master"
    laminix: "github:jackboykin/laminix"
    lanzaboote: "github:nix-community/lanzaboote"
    nix-darwin: "github:nix-darwin/nix-darwin/master"
    nix-homebrew: "github:zhaofengli/nix-homebrew"
    nixpkgs: "github:NixOS/nixpkgs/nixos-unstable-small"
    quarry: "github:jackboykin/quarry"
    rust-overlay: "github:oxalica/rust-overlay"
    sops-nix: "github:Mic92/sops-nix"
    writ: "github:jackboykin/writ"
  }
  let sources = {
    ffmpeg: "git+https://git.ffmpeg.org/ffmpeg.git?shallow=1"
    homebrew-cask: "github:homebrew/homebrew-cask"
    homebrew-core: "github:homebrew/homebrew-core"
    kwi: "github:KDE/kwi"
    little-arms: "github:jackboykin/little-arms"
    phoenix-patcher: "github:Vendicated/DiscordPhoenixPatcher"
    pi: "github:earendil-works/pi"
    radiance: "git+https://codeberg.org/StillDeadcode/radiance?shallow=1"
    rex: "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz"
    rustingstrata: "github:RustingStudio/RustingStrata"
    stel: "git+file:///home/jack/Projects/stel?ref=master"
  }
  let z = if ([zig zig-nightly zls] | any $pick) { zig-index }
  $env.GH_TOKEN = try { gh auth token | str trim } catch { "" }
  let packages = {
    agy: {|| agy}
    bramble: {|| bramble ($old | get -o bramble)}
    bun: {|| systems {x86_64-linux: '@oven/bun-linux-x64', aarch64-darwin: '@oven/bun-darwin-aarch64'} {|name| npm $name canary } }
    claude-code: {|| claude-code}
    discord-phoenix: {|| discord-phoenix}
    firefox: {|| firefox ($old | get -o firefox)}
    ghostty: {|| ghostty ($old | get -o ghostty)}
    libghostty-vt: {|| libghostty-vt}
    libplacebo: {|| gh-tag haasn/libplacebo libplacebo ($old | get -o libplacebo)}
    linux: {|| linux}
    linux-firmware: {|| linux-firmware}
    llvm: {|| gh-digest llvm/llvm-project 'LLVM-(?<v>[\d.]+)-Linux-X64\.tar\.zst'}
    mesa: {|| mesa ($old | get -o mesa)}
    mpv: {|| gh-tag mpv-player/mpv mpv ($old | get -o mpv)}
    python: {|| systems {x86_64-linux: 'cpython-(?<v>\d+\.\d+\.\d+)\+\d+-x86_64_v4-unknown-linux-gnu-install_only_stripped\.tar\.gz', aarch64-darwin: 'cpython-(?<v>\d+\.\d+\.\d+)\+\d+-aarch64-apple-darwin-install_only_stripped\.tar\.gz'} {|asset| gh-digest astral-sh/python-build-standalone $asset } }
    rocm: {|| rocm ($old | get -o rocm)}
    rustnet: {|| gh-digest domcyrus/rustnet 'rustnet-v(?<v>[\d.]+)-aarch64-apple-darwin\.tar\.gz'}
    splash: {|| gh-digest incoai/splash 'splash-(?<v>[\d.]+)-arm64-macos26\.tar\.gz'}
    uv: {|| systems {x86_64-linux: 'uv-x86_64-unknown-linux-musl\.tar\.gz', aarch64-darwin: 'uv-aarch64-apple-darwin\.tar\.gz'} {|asset| gh-digest astral-sh/uv $asset } }
    zed: {|| systems {x86_64-linux: 'zed-linux-x86_64\.tar\.gz', aarch64-darwin: 'Zed-aarch64\.dmg'} {|asset| gh-digest --pre zed-industries/zed $asset } }
    zig: {|| zigpin $z.stable ($old | get -o zig) $z.hosts}
    zig-nightly: {|| zigpin $z.nightly ($old | get -o zig-nightly) $z.hosts}
    zls: {|| zls $z.stable.version ($old | get -o zls)}
  }
  let unknown = $names | where $it not-in ($flakes | merge $sources | merge $packages)
  if ($unknown | is-not-empty) { error make -u {msg: $"no pin named ($unknown | str join ', ')"} }
  let lock = {|was, refs|
    fetch-all $was ($refs | items {|name, ref| {$name: {|| input $ref ($was | get -o $name)}} } | into record) $pick
  }
  {
    flakes: (do $lock $pins.flakes $flakes)
    sources: (do $lock $pins.sources $sources)
    packages: (fetch-all $old $packages $pick)
  } | to json | $"($in)\n" | save -f $path
}
