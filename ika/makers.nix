# How makers say what they have. An address is its own pattern: what stands where the version stood, and looks like one, is
# another version. Most need no more than that, and the list it is in: a directory, or a repository's tags
steps:
with steps; let
  # ---- those with a way of their own. What the address matches are the groups; what comes of it is the version, and where it is
  ours = let
    unreadable = no "its list reads differently now";
    # at the old address, with the new version in it; or at another
    same = pin: version: if isString version && version != "" then done (pin // {inherit version; url = replaceStrings [pin.version] [version] pin.url;}) else unreadable;
    is = pin: version: url: if isString version && version != "" && isString url then done (pin // {inherit version url;}) else unreadable;
    # of what comes from outside nothing has to be there
    dig = foldl' (set: name: set.${name} or null);
    before = pin: file: head (cut "-${pin.version}" file);
    pypi = name: json "https://pypi.org/pypi/${name}/json";
    zigs = json "https://ziglang.org/download/index.json";
    zig = all: highest (["0"] ++ attrNames (removeAttrs all ["master"]));
    tags = pattern: repo: next: ask ["refs" repo ""] (said: next (highest (filter (v: v != null) (map (part "[0-9a-f]+ ${pattern}") (lines said)))));
    rex = next: ask ["packed" "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz" "rex/sources.json"] (said: next (fromJSON said));
  in {
    "https://(pypi\\.io|files\\.pythonhosted\\.org/packages/source)/.*/([^/]+)" = pin: g: pypi (before pin (elemAt g 1)) (all: same pin (dig all ["info" "version"]));
    "https://files\\.pythonhosted\\.org/.*/([^/]+)" = pin: g: let
      # which Python and which machine it is for
      kind = name: [(filter isString (split "[0-9]+" name)) (head (each "(cp3[0-9]+|py3)" name ++ [null]))];
    in
      pypi (before pin (head g)) (all: let
        version = dig all ["info" "version"];
        file = find (f: kind f.filename == kind (head g)) (all.urls or []);
      in
        if file == null then same pin version else is pin version (file.url or null));
    "https://static\\.crates\\.io/crates/([^/]+)/.*" = pin: g: json "https://crates.io/api/v1/crates/${head g}" (all: let
      version = dig all ["crate" "max_stable_version"];
    in
      if version == null then unreadable
      else is pin (head (cut "+" version)) "https://static.crates.io/crates/${head g}/${head g}-${replaceStrings ["+"] ["%2B"] version}.crate");
    "https://registry\\.npmjs\\.org/(.+)/-/.*" = pin: g: json "https://registry.npmjs.org/${head g}" (all: same pin (dig all ["dist-tags" (if length (cut "canary" pin.version) > 1 then "canary" else "latest")]));
    "https://static\\.rust-lang\\.org/.*" = pin: _: get "https://static.rust-lang.org/dist/channel-rust-stable.toml" (said: same pin (between "[pkg.rust]\nversion = \"" " " said));
    "(https://gitlab\\.[^/]+/api/v4/projects/[0-9]+/packages)/generic/([^/]+)/.*" = pin: g: json "${head g}?package_name=${elemAt g 1}&order_by=created_at&sort=desc&per_page=100" (all:
      same pin (highest (filter (v: match "[0-9.]+" v != null) (map (p: p.version or "") all))));
    "https://sqlite\\.org/.*" = pin: _: get "https://sqlite.org/download.html" (said: let
      file = head (sort (a: b: a > b) (map head (each "([0-9]{4}/sqlite-src-[0-9]+)" said)) ++ [null]);
      n = i: toString (fromJSON (part "0?([0-9]+)" (substring (stringLength file - 7 + i) (if i == 0 then 1 else 2) file)));
    in
      if file == null then unreadable else is pin "${n 0}.${n 1}.${n 3}" "https://sqlite.org/${file}.zip");
    ".*/python-build-standalone/.*%2B[0-9]+-(.*)" = pin: g: json "https://raw.githubusercontent.com/astral-sh/python-build-standalone/latest-release/latest-release.json" (latest: let
      at = latest.asset_url_prefix or "";
    in
      get "${at}/SHA256SUMS" (said: let
        found = find (m: m != null) (map (match ".*cpython-(${literal pin.line}[.][0-9]*)[+]([0-9]*-${literal (head g)})") (lines said));
      in
        if found == null then unreadable else is pin (head found) "${at}/cpython-${head found}%2B${elemAt found 1}"));
    "https://archive\\.mozilla\\.org/(pub/firefox/nightly)/.*" = pin: g: json "https://product-details.mozilla.org/1.0/firefox_versions.json" (versions: let
      version = versions.FIREFOX_NIGHTLY or "";
      at = "https://archive.mozilla.org/${head g}";
      file = "firefox-${version}.en-US.linux-x86_64";
    in
      json "${at}/latest-mozilla-central/${file}.json" (made: let
        day = match "(....)(..)(..)(..)(..)(..)" (made.buildid or "");
      in
        if day == null then unreadable else is pin version "${at}/${head day}/${elemAt day 1}/${join "-" day}-mozilla-central/${file}.tar.xz"));
    "https://canary\\.dl2\\.discordapp\\.net/.*" = pin: _: json "https://updates.discord.com/distributions/phoenix/manifests/latest?platform=linux&arch=x64&channel=canary" (all:
      is pin (join "." (map toString (all.full.host_version or []))) (all.full.url or null));
    "(.*/antigravity-cli)/[^/]+/([^/]+)/.*" = pin: g: get "${head g}/latest" (latest: json "${head g}/${head (lines latest)}/manifest.json" (all: is pin (all.version or null) (dig all ["platforms" (elemAt g 1) "url"])));
    "(https://downloads\\.claude\\.ai/claude-code-releases)/.*" = pin: g: json "https://registry.npmjs.org/@anthropic-ai/claude-code/next" (next: get "${head g}/latest" (latest: same pin (highest ([(next.version or "0")] ++ lines latest))));
    # the zig of every night, and the newest other one. zls goes by that
    "https://ziglang\\.org/builds/.*(aarch64-macos|x86_64-linux).*" = pin: g: zigs (all: is pin (dig all ["master" "version"]) (dig all ["master" (head g) "tarball"]));
    "https://ziglang\\.org/download/.*(aarch64-macos|x86_64-linux).*" = pin: g: zigs (all: is pin (zig all) (dig all [(zig all) (head g) "tarball"]));
    "https://builds\\.zigtools\\.org/.*(aarch64-macos|x86_64-linux).*" = pin: g: zigs (all:
      json "https://releases.zigtools.org/v1/zls/select-version?zig_version=${zig all}&compatibility=full" (zls: is pin (zls.version or null) (dig zls [(head g) "tarball"])));
    "https://release\\.files\\.ghostty\\.org/.*" = pin: _: tags "vt-([0-9.]*)" "https://github.com/ghostty-org/ghostty" (same pin);
    "https://dbaeumer\\.gallery.*" = pin: _: tags "release/([0-9.]*)" "https://github.com/microsoft/vscode-eslint" (same pin);
    "https://dl\\.superlogical\\.com/.*" = pin: _: ask ["leads" "https://blob.superlogical.com/download/rex-win32/preview/latest.exe"] (said: same pin (part ".*Rex-([0-9.]+-[0-9]+)-x64[.]exe" (head (lines said ++ [""]))));
    "https://pkgs\\.superlogical\\.com/.*" = pin: _: rex (all: same pin (all.version or null));
    "https://blob\\.superlogical\\.com/.*(linux|darwin).*" = pin: g: rex (all: is pin (all.version or null) (dig all ["systems" {linux = "x86_64-linux"; darwin = "aarch64-darwin";}.${head g} "url"]));
    # Apple's list of what there is for every macOS. The newest has the compiler, and says in another file what it is called
    "https://swcdn\\.apple\\.com/.*/([^/]+)" = pin: g: get "https://swscan.apple.com/content/catalogs/others/index-27-26-15-14-13-12-10.16-10.15-10.14-10.13-10.12-10.11-10.10-10.9-mountainlion-lion-snowleopard-leopard.merged-1.sucatalog" (said: let
      parts = cut "/CLTools_Executables.pkg<" said;
      # what stands before it is its address, and what follows its day, and the file that says more
      made = i: {
        at = last (cut "https://swcdn.apple.com" (elemAt parts i));
        day = between "<date>" "</date>" (elemAt parts (i + 1));
        more = elemAt parts (i + 1);
      };
      new = head (sort (a: b: a.day > b.day) (filter (m: m.day != null) (genList made (length parts - 1))) ++ [null]);
      dist = find (f: match ".*English[.]dist" f != null) (map (f: head (cut "<" f)) (tail (cut "https://swdist.apple.com${new.at}/" new.more)));
    in
      if new == null || dist == null then unreadable
      else get "https://swdist.apple.com${new.at}/${dist}" (told:
        is pin (find (v: v != null) (map (part ".*CLTools_Executables.* version=\"([0-9]*[.][0-9]*)[.].*") (lines told))) "https://swcdn.apple.com${new.at}/${head g}"));
    "https://api\\.snapcraft\\.io/.*" = pin: _: ask ["json" "https://api.snapcraft.io/v2/snaps/info/spotify?fields=version,download" "Snap-Device-Series: 16"] (said: let
      stable = find (c: dig c ["channel" "name"] == "stable") ((fromJSON said).channel-map or []);
    in
      is pin (dig stable ["version"]) (dig stable ["download" "url"]));
  };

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
    at = i: v: head (drop i v ++ [0]);
    old = numbers was;
    new = numbers now;
    odd = x: x - x / 2 * 2 == 1;
    zero = v: match "0[0-9].*" v != null;
    second = at 1 new;
    third = at 2 new;
  in
    (zero now -> zero was)
    && at 0 new <= 10 * at 0 old + 10
    && (at 0 new > 1000) == (at 0 old > 1000)
    && (third >= 90 && third <= 99 -> at 2 old >= 80)
    && (match ".*(gnome\\.org|GNOME|gstreamer|isc\\.org|perl).*" url != null -> (odd second -> odd (at 1 old)) && (second >= 90 -> at 1 old >= 90));

  # of these names, those that could stand here: [{now; name;}], newest first
  could = pin: place: names: let
    s = spot place pin.version;
    day = "[0-9]{8}";
    like = text: join day (map literal (filter isString (split day text)));
    begins = head (split day s.before);
    fits = f: f.now != null && !(newer s.was f.now) && steady pin.url s.was f.now && (pin ? line -> has "${pin.line}." "${plain f.now}.");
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
  refs = pin: repo: next: ask ["refs" repo (pin.branch or "")] (said: let all = map (cut " ") (lines said); in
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
    there = name: let it = to [name]; in if it.url == pin.url then done it else ask ["age" it.url] (day: if lines day == [] then no "its files are not there" else done it);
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
    else ask ["links" (from "${at}/")] (said: first (map deeper (take 4 (could pin place (lines said)))) "not even the one we have is listed");
  # SourceForge has a list of whole addresses
  forge = pin: project: get "https://sourceforge.net/projects/${project}/rss" (said: let
    all = filter (at: at != null) (map (l: between "/files/" "/download" (head (cut "<" l))) (tail (cut "<link>" said)));
    file = baseNameOf pin.url;
    new = newest pin file (map baseNameOf all);
  in
    if new.name == file then done pin
    else done (pin // {inherit (new) version; url = "https://downloads.sourceforge.net/project/${project}/${find (f: baseNameOf f == new.name) all}";}));
  # what nixpkgs has finished. Who builds it says what came last of a job, which is one package for one system: so nobody has to
  # guess which of many of that name it is. The same version built anew is no news
  finished = pin: ask ["json" "https://hydra.nixos.org/job/nixpkgs/unstable/${pin.branch}/latest" "Accept: application/json"] (said: let
    built = fromJSON said;
    name = after (stringLength "/nix/store/" + 33);
    outputs = listToAttrs (map (o: {name = name o.path; value = o.path;}) (attrValues (built.buildoutputs or {})));
    new = newest pin (name pin.path) (attrNames outputs);
    path = outputs.${new.name} or null;
  in
    if path == null then no "its job builds something else now"
    else if !(newer new.version pin.version) then done pin
    else done (pin // {inherit (new) version; inherit path; url = "https://cache.nixos.org/${substring (stringLength "/nix/store/") 32 path}.narinfo";}));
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
    else if pin ? path then finished pin
    else if at != null then ours.${at} pin (match at pin.url)
    else if project != null then forge pin (elemAt project 1)
    else if commit != null then commits pin (host.repo or pin.url) commit
    else if host != null then tagged pin host
    else inside pin (join "/" (take 3 parts)) (drop 3 parts);
}
