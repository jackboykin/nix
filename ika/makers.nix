# How makers say what they have. An address is its own pattern: what stands where the version stood, and looks like one, is
# another version. Most need no more than that, and the list it is in: a directory, or a repository's tags
steps:
with steps; let
  # ---- those with a way of their own. What the address matches is $1, $2..., the pin is $url, $version and $line. Said is
  # the version, and the address, if it is more than the old one with the new version in it
  ours = {
    "https://(pypi\\.io|files\\.pythonhosted\\.org/packages/source)/.*/([^/]+)" = ''json "https://pypi.org/pypi/''${2%%-"$version"*}/json" | jq -r .info.version'';
    "https://files\\.pythonhosted\\.org/.*/([^/]+)" = ''json "https://pypi.org/pypi/''${1%%-"$version"*}/json" | jq -r --arg f "$1" 'def kind: [gsub("[0-9]+"; ""), ([scan("cp3[0-9]+|py3")] | first)]; .info.version, (.urls[] | select((.filename | kind) == ($f | kind)) | .url)' '';
    "https://static\\.crates\\.io/crates/([^/]+)/.*" = ''json "https://crates.io/api/v1/crates/$1" | jq -r --arg n "$1" '.crate.max_stable_version | split("+")[0], "https://static.crates.io/crates/\($n)/\($n)-\(sub("[+]"; "%2B")).crate"' '';
    "https://registry\\.npmjs\\.org/(.+)/-/.*" = ''case $version in *canary*) tag=canary ;; *) tag=latest ;; esac; json "https://registry.npmjs.org/$1" | jq -r --arg t "$tag" '."dist-tags"[$t]' '';
    "https://static\\.rust-lang\\.org/.*" = ''get https://static.rust-lang.org/dist/channel-rust-stable.toml | grep -A1 '^\[pkg.rust\]' | sed -n 's/^version = "\([0-9.]*\).*/\1/p' '';
    "(https://gitlab\\.[^/]+/api/v4/projects/[0-9]+/packages)/generic/([^/]+)/.*" = ''json "$1?package_name=$2&order_by=created_at&sort=desc&per_page=100" | jq -r '[.[].version | select(test("^[0-9.]+$"))] | max_by(split(".") | map(tonumber))' '';
    "https://sqlite\\.org/.*" = ''get https://sqlite.org/download.html | grep -oE '[0-9]{4}/sqlite-src-[0-9]+' | sort | tail -n 1 | awk '{n = substr($0, length($0) - 6); printf "%d.%d.%d\nhttps://sqlite.org/%s.zip\n", substr(n, 1, 1), substr(n, 2, 2), substr(n, 4, 2), $0}' '';
    ".*/python-build-standalone/.*%2B[0-9]+-(.*)" = ''at=$(json https://raw.githubusercontent.com/astral-sh/python-build-standalone/latest-release/latest-release.json | jq -r .asset_url_prefix); get "$at/SHA256SUMS" | sed -n "s|.*cpython-\($line\.[0-9]*\)+\([0-9]*-$1\)\$|\1\n$at/cpython-\1%2B\2|p" '';
    "https://archive\\.mozilla\\.org/(pub/firefox/nightly)/.*" = ''v=$(json https://product-details.mozilla.org/1.0/firefox_versions.json | jq -r .FIREFOX_NIGHTLY); at=https://archive.mozilla.org/$1 f=firefox-$v.en-US.linux-x86_64; echo "$v"; json "$at/latest-mozilla-central/$f.json" | jq -r .buildid | sed -E "s|(....)(..)(..)(..)(..)(..)|$at/\1/\2/\1-\2-\3-\4-\5-\6-mozilla-central/$f.tar.xz|"'';
    "https://canary\\.dl2\\.discordapp\\.net/.*" = ''json 'https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=x64&channel=canary' | jq -r '.full | (.host_version | map(tostring) | join(".")), .url' '';
    "(.*/antigravity-cli)/[^/]+/([^/]+)/.*" = ''json "$1/$(get "$1/latest")/manifest.json" | jq -r --arg s "$2" '.version, .platforms[$s].url' '';
    "(https://downloads\\.claude\\.ai/claude-code-releases)/.*" = ''{ json https://registry.npmjs.org/@anthropic-ai/claude-code/next | jq -r .version; get "$1/latest"; echo; } | grep . | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1'';
    # the zig of every night, and the newest other one. zls goes by that
    "https://ziglang\\.org/builds/.*(aarch64-macos|x86_64-linux).*" = ''json https://ziglang.org/download/index.json | jq -r --arg s "$1" '.master | .version, .[$s].tarball' '';
    "https://ziglang\\.org/download/.*(aarch64-macos|x86_64-linux).*" = ''json https://ziglang.org/download/index.json | jq -r --arg s "$1" 'del(.master) | to_entries | max_by(.key | split(".") | map(tonumber)) | .key, .value[$s].tarball' '';
    "https://builds\\.zigtools\\.org/.*(aarch64-macos|x86_64-linux).*" = ''zig=$(json https://ziglang.org/download/index.json | jq -r 'del(.master) | keys | max_by(split(".") | map(tonumber))'); json "https://releases.zigtools.org/v1/zls/select-version?zig_version=$zig&compatibility=full" | jq -r --arg s "$1" '.version, .[$s].tarball' '';
    "https://release\\.files\\.ghostty\\.org/.*" = ''refs https://github.com/ghostty-org/ghostty "" | sed -n 's/.* vt-\([0-9.]*\)$/\1/p' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1'';
    "https://dbaeumer\\.gallery.*" = ''refs https://github.com/microsoft/vscode-eslint "" | sed -n 's|.* release/\([0-9.]*\)$|\1|p' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1'';
    "https://dl\\.superlogical\\.com/.*" = ''curl -sIL -o /dev/null -w '%{url_effective}\n' https://blob.superlogical.com/download/rex-win32/preview/latest.exe | sed -nE 's/.*Rex-([0-9.]+-[0-9]+)-x64\.exe$/\1/p' '';
    "https://pkgs\\.superlogical\\.com/.*" = ''get https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz | bsdtar xOf - rex/sources.json | jq -r .version'';
    "https://blob\\.superlogical\\.com/.*" = ''get https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz | bsdtar xOf - rex/sources.json | jq -r '.version, .systems."x86_64-linux".url' '';
    "https://api\\.snapcraft\\.io/.*" = ''json -H 'Snap-Device-Series: 16' 'https://api.snapcraft.io/v2/snaps/info/spotify?fields=version,download' | jq -r '."channel-map"[] | select(.channel.name == "stable") | .version, .download.url' '';
  };
  own = pin: shell: groups:
    ask "set -- ${join " " (map (g: q (if g == null then "" else g)) groups)}; url=${q pin.url} version=${q pin.version} line=${q (pin.line or "")}; ${shell}" (said: let
      l = lines said;
      version = head l;
    in
      if l == [] then no "its list reads differently now"
      else done (pin // {inherit version; url = if length l > 1 then elemAt l 1 else replaceStrings [pin.version] [version] pin.url;}));

  # ---- versions, as they are written in addresses
  number = "20[0-9][0-9]_[0-9][0-9]_[0-9][0-9]\\.[0-9a-f]{7}|[0-9]+([._-][0-9]+)*(p[0-9]+|[a-z])?";
  # where in this name the version stands, in whatever way it is written there: {before; was; behind;}
  spot = name: version: let
    wanted = numbers version;
    # the same numbers, or the first of them, or zeros after them
    same = n: n != [] && (n == take (length n) wanted || take (length wanted) n == wanted && all (x: x == 0) (drop (length wanted) n));
    text = parts: join "" (map (p: if isString p then p else head p) parts);
    found = pattern: let parts = split pattern name; in filter (f: same (numbers f.was)) (genList (i: {
      was = head (elemAt parts (2 * i + 1));
      before = text (take (2 * i + 1) parts);
      behind = text (drop (2 * i + 2) parts);
    }) (length parts / 2));
    whole = filter (f: match ".*[0-9]" f.before == null && match "[.]?[0-9].*" f.behind == null) (found "(${literal version})");
  in
    if match number version != null && whole != [] then head whole
    else foldl' (a: b: if a == null || length (numbers b.was) > length (numbers a.was) then b else a) null
      (found "([0-9]+([._][0-9]+)*(p[0-9]+)?)" ++ found "([0-9]+([._][0-9]+)*[a-z])" ++ found "([0-9]+([._-][0-9]+)*)");

  # no test release, by the habits of who makes them: GNOME, ISC and Perl have the odd ones for that, others 90 and up
  steady = url: was: now: let
    at = i: v: head (drop i (numbers v) ++ [0]);
    odd = x: x - x / 2 * 2 == 1;
    zero = v: match "0[0-9].*" v != null;
    second = at 1 now;
    third = at 2 now;
  in
    (zero now -> zero was)
    && at 0 now <= 10 * at 0 was + 10
    && (at 0 now > 1000) == (at 0 was > 1000)
    && (third >= 90 && third <= 99 -> at 2 was >= 80)
    && (match ".*(gnome\\.org|GNOME|gstreamer|isc\\.org|perl).*" url != null -> (odd second -> odd (at 1 was)) && (second >= 90 -> at 1 was >= 90));

  # of these names, those that could stand here: [{now; name;}], newest first
  could = pin: place: names: let
    s = spot place pin.version;
    day = "[0-9]{8}";
    like = text: join day (map literal (filter isString (split day text)));
    begins = head (split day s.before);
    fits = f: f.now != null && steady pin.url s.was f.now && (pin ? line -> has "${pin.line}." "${plain f.now}.");
  in
    if s == null then []
    else sort (a: b: newer a.now b.now) (filter fits (map (name: {
      inherit name;
      now = if has begins name then part "${like s.before}(${number})${like s.behind}" name else null;
    }) names));
  # the version, where the address writes it in its own way
  bump = version: was: now:
    if was == version then now
    else if length (cut (plain was) version) > 1 then replaceStrings [(plain was)] [(plain now)] version
    else plain now;
  # {name; version;} of the newest that could stand here, or of what does
  newest = pin: place: names: let new = head (could pin place names ++ [{name = place; now = null;}]); in
    {inherit (new) name; version = if new.now == null then pin.version else bump pin.version (spot place pin.version).was new.now;};

  # ---- a git host: its tags, or a branch
  hosted = address: let
    raw = match "https://raw\\.githubusercontent\\.com/([^/]+/[^/]+)/(.*)" address;
    url = if raw == null then address else "https://github.com/${head raw}/raw/${elemAt raw 1}";
    m = match "(https://[^/]+/[^?]*[^/-])/(-/releases|(-/)?(archive|releases/download|raw|tarball|snapshot))/(refs/tags/)?([^?]+).*" url;
  in
    if m == null then null
    else {repo = replaceStrings [".git\n" "\n"] ["" ""] "${head m}\n"; rest = replaceStrings ["%2B"] ["+"] (elemAt m 5);};
  # the commit of its branch, and {tag = commit;}
  refs = pin: repo: next: ask "refs ${q repo} ${q (pin.branch or "")}" (said: let all = map (cut " ") (lines said); in
    next (head (head all)) (listToAttrs (map (t: {name = elemAt t 1; value = head t;}) (tail all))));
  commits = pin: repo: commit: refs pin repo (branch: tags: let
    tag = if pin ? branch then null else find (t: tags.${t} == commit && spot t pin.version != null) (attrNames tags);
    new = newest pin tag (attrNames tags);
    to = other: more: done (pin // {url = replaceStrings [commit] [other] pin.url;} // (if pin ? rev then {rev = other;} else {}) // more);
  in
    if tag != null then to tags.${new.name} {inherit (new) version; tag = new.name;}
    else if branch == commit then done pin
    else to branch (if has pin.version commit then {version = substring 0 (stringLength pin.version) branch;} else {}));
  tagged = pin: {repo, rest}: refs pin repo (_: tags: let
    here = t: rest == t || has "${t}/" rest || has "${t}." rest || length (cut "-${t}." rest) > 1;
    tag = foldl' (a: t: if here t && stringLength t > stringLength a then t else a) "" (attrNames tags);
    s = spot tag pin.version;
    to = names: let
      new = newest pin tag names;
      # what comes after the tag can have the version again, in its own way or the tag's
      behind = replaceStrings [s.was pin.version] [(spot new.name new.version).was new.version] (join tag (tail (cut tag rest)));
    in
      if new.name == tag then pin // {inherit tag;}
      else pin // {inherit (new) version; tag = new.name; url = head (cut tag (replaceStrings ["%2B"] ["+"] pin.url)) + new.name + behind;};
    # a tag can be there before its files are, or without any
    there = name: let it = to [name]; in if it.url == pin.url then done it else ask "age ${q it.url}" (day: if lines day == [] then no "its files are not there" else done it);
  in
    if tag == "" then no "its tag is not among the maker's"
    else if s == null then no "no version in the tag ${tag}"
    else if match ".*/releases/download/.*" pin.url == null then done (to (attrNames tags))
    else first (map (c: there c.name) (could pin tag (attrNames tags)) ++ [(done (to []))]) "");

  # ---- a directory: down from the first part of the address that speaks of a version. A few have their list elsewhere
  elsewhere = {
    "https://ftpmirror.gnu.org/gnu/" = "https://ftp.gnu.org/gnu/";
    "https://ftpmirror.gnu.org/" = "https://ftp.gnu.org/gnu/";
    "https://curl.se/ca/" = "https://curl.se/docs/caextract.html#";
    "https://duktape.org/" = "https://duktape.org/download.html#";
    "https://marlam.de/msmtp/releases/" = "https://marlam.de/msmtp/download#";
  };
  from = at: let e = find (e: has e at) (sort (a: b: stringLength a > stringLength b) (attrNames elsewhere)); in
    if e == null then at else head (cut "#" (elsewhere.${e} + after (stringLength e) at));
  inside = pin: at: parts: let
    place = head parts;
    deeper = c: if tail parts == [] then done (pin // {url = "${at}/${c.name}"; version = bump pin.version (spot place pin.version).was c.now;}) else inside pin "${at}/${c.name}" (tail parts);
  in
    if parts == [] then no "no version in the address"
    else if spot place pin.version == null then inside pin "${at}/${place}" (tail parts)
    else ask "links ${q (from "${at}/")}" (said: first (map deeper (take 4 (could pin place (lines said)))) "not even the one we have is listed");
  # SourceForge has a list of whole addresses
  forge = pin: project: ask "forge ${q project}" (said: let
    file = baseNameOf pin.url;
    new = newest pin file (map baseNameOf (lines said));
  in
    if new.name == file then done pin
    else done (pin // {inherit (new) version; url = "https://downloads.sourceforge.net/project/${project}/${find (f: baseNameOf f == new.name) (lines said)}";}));
in {
  inherit hosted spot;
  # the pin as its makers would have it now
  now = pin: let
    at = find (at: match at pin.url != null) (attrNames ours);
    host = hosted pin.url;
    commit = pin.rev or (part ".*([0-9a-f]{40}).*" pin.url);
    project = match "https://downloads\\.sourceforge\\.net/(project/)?([^/]+)/.+" pin.url;
    parts = cut "/" pin.url;
  in
    if pin.line or null == pin.version then done pin
    else if at != null then own pin ours.${at} (match at pin.url)
    else if project != null then forge pin (elemAt project 1)
    else if commit != null then commits pin (host.repo or pin.url) commit
    else if host != null then tagged pin host
    else inside pin (join "/" (take 3 parts)) (drop 3 parts);
}
