# What the makers have, what of it goes together, and what closes a hole. Everything that comes from outside is in `answers`,
# and `wants` is what is still to be asked
args @ {
  answers, # where they are
  only ? "", # what was asked for, each on a line; all, if nothing
  set ? "", # the moves that are taken
  why ? "", # not
  ... # for `add` and `back`, see there
}: let
  names = steps.lines only;
  steps = import ./steps.nix;
  makers = import ./makers.nix steps;
  inherit (steps) after all any ask between attrNames attrValues concatMap cut done drop elem elemAt filter find fromJSON groupBy has head isString join json length lines listToAttrs match no numbers part pathExists readFile replaceStrings sort split stringLength substring take walk;
  inherit (makers) hosted spot;
  words = s: filter (w: w != "") (cut " " s);
  unique = list: attrNames (listToAttrs (map (name: {inherit name; value = null;}) list));
  # each in a file that is called what its answer will be
  questions = list: listToAttrs (map (words: {name = steps.key words; value = join "\n" words;}) (wanted list));
  # texts by the path of their file, as directories
  tree = all: builtins.mapAttrs (_: group:
    if (head group).rest == "" then (head group).text else tree (listToAttrs (map (f: {name = f.rest; value = f.text;}) group))) (groupBy (f: f.first) (map (path: {
      first = head (cut "/" path);
      rest = join "/" (drop 1 (cut "/" path));
      text = all.${path};
    }) (attrNames all)));
  wanted = filter (w: w != null);

  # ---- what is here
  files = ["apple/pins.json"] ++ map (f: "packages/sources/${f}") (attrNames (builtins.readDir ../packages/sources));
  text = listToAttrs (map (name: {inherit name; value = readFile (../. + "/${name}");}) files);
  have = builtins.mapAttrs (_: fromJSON) text;
  every = concatMap (file: map (name: {inherit file name; pin = have.${file}.${name};}) (attrNames have.${file})) files;
  noes = fromJSON (readFile ./noes.json); # an address, and why not

  # ---- holes: both lists are fetched whole, so nobody is told what is here
  alpine = part: next: json "https://secdb.alpinelinux.org/edge/${part}.json" (said: next (map (p: p.pkg) said.packages));
  lists = walk answers (alpine "main" (main: alpine "community" (community: json "https://security-tracker.debian.org/tracker/data/json" (debian: done {
    alpine = listToAttrs (map (p: {inherit (p) name; value = p.secfixes;}) (main ++ community));
    inherit debian;
  }))));
  # {hole = [the versions that have it closed];}, by what a package is called there
  closed = name: let
    a = lists.value.alpine.${name} or {};
    d = lists.value.debian.${name} or {};
    # what a distribution closed by itself says nothing of the maker's version
    upstream = v: head (split "[+~]" (let m = match "([0-9]+:)?(.*)-[^-]*" v; in if m == null then v else elemAt m 1));
    fixed = c: let r = d.${c}.releases; in
      if r.sid.status or "" != "resolved" then [] else map upstream (filter (v: v != "" && length (cut "+deb" v) == 1) (map (x: x.fixed_version or "") (attrValues r)));
  in
    builtins.mapAttrs (_: map (x: numbers x.value)) (groupBy (x: x.name) (
      concatMap (v: map (c: {name = head (cut " " c); value = head (cut "-r" v);}) a.${v}) (attrNames a)
      ++ concatMap (c: map (value: {name = c; inherit value;}) (fixed c)) (attrNames d)));
  closedOf = builtins.mapAttrs (name: _: closed name) (lists.value.alpine // lists.value.debian);
  holes = e: pin: let
    plain = replaceStrings ["py-" "-extra"] ["" ""] e.name;
    ours = numbers pin.version;
    # the line it is on says when it was closed there, and if none does, the newest
    isOpen = versions: let
      by = sort (a: b: a < b) versions;
      since = head (filter (v: take 2 v == take 2 ours) by ++ drop (length by - 1) by);
    in
      !(elem [0] by || elem [] by) && ours < since;
    known = find (n: lists.value.alpine ? ${n} || lists.value.debian ? ${n});
    there = wanted [
      (known [plain "py3-${plain}" "${plain}3" "qt6-${e.name}" (if has "lib" e.name then after 3 e.name else e.name)])
      (known [plain "python-${plain}" "qt6-${after 2 e.name}" "${e.name}${pin.line or ""}"])
    ];
  in
    if !(lists ? value) || ours == [] then [] else unique (concatMap (n: let c = closedOf.${n}; in filter (h: isOpen c.${h}) (attrNames c)) there);

  # ---- what is new
  look = pin: walk answers (makers.now pin);
  moved = a: b: a.url != b.url || a.rev or "" != b.rev or "";
  # remembered for the pins it was found for, so that it is worked out once
  found = "found-${builtins.hashString "sha256" (join "" (attrValues text))}";
  looked = if pathExists "${answers}/${found}" then fromJSON (readFile "${answers}/${found}") else map (e: let
    newest = look e.pin;
    bad = holes e e.pin;
    # the smallest step that closes a hole, and the big one in its own time
    near = if bad == [] then {} else look (e.pin // {line = join "." (take 2 (filter isString (split "[._]" e.pin.version)));});
    small = near ? value && moved near.value e.pin && holes e near.value == [];
  in
    e // {
      inherit bad;
      to = if small && newest ? value then removeAttrs near.value (if e.pin ? line then [] else ["line"]) else newest.value or null;
      wants = wanted [(newest.wants or null) (near.wants or null)];
      why = newest.why or null;
    }) (filter (e: !(e.pin ? of)) every);
  fresh = filter (e: e.to != null && moved e.to e.pin) looked;

  # where the releases of this are, and the directory of this one, if it has one for itself
  place = pin: let
    host = hosted pin.url;
    parts = cut "/" pin.url;
    speaks = filter (i: i > 2 && spot (elemAt parts i) pin.version != null) (builtins.genList (i: i) (length parts - 1));
  in
    if pin ? path then {at = "nixpkgs/${head (cut "." pin.branch)}"; dir = null;}
    else if host != null || pin ? rev then {at = dirOf (host.repo or pin.url); dir = null;}
    else if speaks == [] then {at = dirOf pin.url; dir = null;}
    else {at = join "/" (take (head speaks) parts); dir = join "/" (take (elemAt speaks (length speaks - 1) + 1) parts);};
  # one release is one move: the same directory, or the same version from the same owner
  together = e: let p = place e.to; in if p.dir != null then p.dir else "${p.at} ${e.to.version}${if e.to.version == e.pin.version then e.name else ""}";
  named = e: elem e.name names;
  # what only the Mac reads can be called what one of ours is
  title = e: if e.file == "apple/pins.json" && any (o: o.name == e.name && o.file != e.file) every then "lepus/${e.name}" else e.name;
  moves = map (es: let
    e = find (_: true) (filter (x: x.file != "apple/pins.json") es ++ es);
    was = place e.pin;
    host = hosted e.to.url;
    commit = part ".*([0-9a-f]{40}).*" (e.to.rev or e.to.url);
    late = filter (o: let p = place o.pin; in p.dir != null && p.at == was.at && o.pin.version == e.pin.version && !(elem o.name (map (x: x.name) es))) looked;
    by = baseNameOf was.at;
  in {
    pins = es;
    closes = unique (concatMap (x: x.bad) es);
    name = if length es == 1 || was.dir == null then title e else if by == "stable" then "kde" else by;
    was = e.pin.version;
    now = if e.to.version != e.pin.version then e.to.version else if commit == null then "another build" else substring 0 12 commit;
    day = if host == null && !(e.to ? rev) then walk answers (ask ["age" e.to.url] done) else if e.to ? tag then walk answers (ask ["age" (host.repo or e.to.url) e.to.tag] done) else {};
    signed = all (x: x.pin ? signer) es;
    held = any (x: x.pin.held or false) es && !(any named es);
    why = if any named es then null else find (w: w != null) (map (x: noes.${x.to.url} or null) es ++ [(if late == [] then null else "not there yet: ${join " " (map (x: x.name) late)}")]);
  }) (attrValues (groupBy together fresh));
  asked = filter (m: names == [] || any named m.pins || elem m.name names) moves;
  open = filter (m: m.why == null && !m.held) asked;

  # ---- taking it: got once, hashed, and vouched for by who did so before
  archive = ".*/(archive|raw|snapshot|tarball)/.*"; # made by a host, so it is the tag that is signed
  vouched = pin: next: let
    host = hosted pin.url;
    sum = how: next: ask ["sum" how pin.url] (said: next (head (lines said)));
    ours = pin.rev or (part ".*([0-9a-f]{40}).*" pin.url);
    byTag = if !(pin ? tag) then no "no longer signed" else ask (["tagged" (host.repo or pin.url) pin.tag] ++ words pin.signer) (commit:
      if ours == null || ours == head (lines commit) then next else no "the signed tag is for another commit");
    # npm signs a name, a version and a hash
    byNpm = let name = between "https://registry.npmjs.org/" "/-/" pin.url; in
      json "https://registry.npmjs.org/${name}/${pin.version}" (told: sum "sha512" (hash: let
        theirs = told.dist.integrity or "";
      in
        if builtins.convertHash {inherit hash; hashAlgo = "sha512"; toHashFormat = "sri";} != theirs then no "npm has another file there"
        else ask (["sealed" "npm-registry" "${name}@${pin.version}:${theirs}"] ++ map (s: s.sig) (told.dist.signatures or [])) (_: next)));
    # and Anthropic a list of hashes
    byList = let system = dirOf pin.url; in
      ask ["certified" "${dirOf system}/manifest.json" pin.signer] (said: sum "sha256" (hash: let all = fromJSON said; in
        if all.version or "" == pin.version && all.platforms.${baseNameOf system}.checksum or "" == hash then next else no "Anthropic has another file there"));
    # GitHub says which workflow of a repository made a file
    byWorkflow = workflow: let repo = join "/" (take 2 (cut "/" workflow)); in
      sum "sha256" (hash: json "https://api.github.com/repos/${repo}/attestations/sha256:${hash}" (told:
        ask (["attested" pin.url repo "https://github.com/${workflow}"] ++ map (a: builtins.toJSON a.bundle) told.attestations) (_: next)));
  in
    if !(pin ? signer) then next
    else if pin.signer == "npm-registry" then byNpm
    else if pin.signer == "anthropic" then byList
    else if has "github:" pin.signer then byWorkflow (after 7 (replaceStrings ["$version"] [pin.version] pin.signer))
    else if pin ? rev || host != null && match archive pin.url != null then byTag
    else steps.try (ask (["signed" pin.url] ++ words pin.signer) (_: next)) byTag;
  get = pin: if pin ? path then ask ["take" "nixpkgs" pin.path ""] (_: done {inherit (pin) path; inherit pin;}) else ask ["take" (if pin ? rev then "git" else if pin ? flat then "flat" else pin.type or "tar") pin.url (pin.rev or "")] (said: let
    l = lines said;
    date = elemAt l 1;
    # of what has no versions but commits, it is when that was made
    version = if match "[0-9]{14}" pin.version != null then date
      else if match "20[0-9]{6}" pin.version != null && match ".*[0-9a-f]{40}.*" pin.url != null then substring 0 8 date
      else pin.version;
  in
    vouched pin (done {path = elemAt l (length l - 1); pin = removeAttrs pin ["tag"] // {inherit version; hash = head l;};}));
  # what the lock file in a program's new source asks for, of the pins that are its
  locked = program: path: let
    source = f: if pathExists "${path}/${f}" then readFile "${path}/${f}" else "";
    crates = (fromTOML (source "Cargo.lock")).package or [];
    modules = filter (m: m != null) (map (match "[\t ]*(require )?([^ \t]+/[^ \t]+) v([^ \t]+).*") (lines (source "go.mod")));
    last = m: let v = part "(.*)/v[0-9]+" m; in baseNameOf (if v == null then m else v);
  in
    map (e: let
      repo = (hosted e.pin.url).repo;
      crate = find (c: "crate-${c.name}" == e.name && length (cut "#" (c.source or "")) > 1) crates;
      module = find (m: last (elemAt m 1) == baseNameOf repo) modules;
      v = elemAt module 2;
      commit = match ".*-(0\\.)?([0-9]{8})[0-9]{6}-([0-9a-f]{12})" v;
      new = if crate != null then {ref = elemAt (cut "#" crate.source) 1; inherit (crate) version;}
        else if commit != null then {ref = elemAt commit 2; version = elemAt commit 1;}
        else {ref = "v${v}"; version = v;};
      same = crate == null && module == null || length (cut "/${new.ref}" e.pin.url) > 1;
    in
      e // {got = walk answers (if same then done {inherit (e) pin; path = "";} else get (e.pin // {inherit (new) version; url = "${repo}/archive/${new.ref}.tar.gz";}));}) (filter (e: e.pin.of or "" == program) every);
  taking = map (m: let
    own = map (e: e // {got = walk answers (get e.to);}) m.pins;
    parts = own ++ concatMap (e: if e.got ? value && e.file != "apple/pins.json" then locked e.name e.got.value.path else []) own;
    bad = find (e: e.got ? why) parts;
  in
    m // {inherit parts; wants = concatMap (e: wanted [(e.got.wants or null)]) parts; why = if bad == null then null else "${bad.name}: ${bad.got.why}";}) open;
  ready = filter (m: m.wants == [] && m.why == null) taking;
  chosen = filter (m: elem m.name (lines set)) ready;

  # ---- pins, as they are written, with these moves in them
  order = ["version" "url" "rev" "branch" "hash" "type" "flat" "path" "line" "signer" "of" "flake" "held"];
  write = file: new: let
    string = builtins.toJSON;
    pins = have.${file} // listToAttrs new;
    one = name: "  ${string name}: {\n${join ",\n" (map (k: "    ${string k}: ${string pins.${name}.${k}}") (filter (k: pins.${name} ? ${k}) order))}\n  }";
  in "{\n${join ",\n" (map one (attrNames pins))}\n}\n";
  taken = file: concatMap (m: map (e: {inherit (e) name; value = e.got.value.pin;}) (filter (e: e.file == file) m.parts)) chosen;

  # ---- what one sees
  pad = n: s: s + join "" (builtins.genList (_: " ") (if stringLength s < n then n - stringLength s else 1));
  some = list: join " " (take 3 list) + (if length list > 3 then " and ${toString (length list - 3)} more" else "");
  count = m: if length m.pins > 1 then " (${toString (length m.pins)})" else "";
  row = m: "  ${pad 27 (m.name + count m)}${pad 46 "${pad 19 m.was}→ ${m.now}"}${pad 10 (if m.signed then "signed" else "")}${pad 12 (head (lines (m.day.value or "") ++ [""]))}${if m.why != null then m.why else some m.closes}";
  section = name: list: line: if list == [] then "" else "${name}\n${join "\n" (map line (sort (a: b: a.name < b.name) list))}\n\n";
  table = section "closes holes" (filter (m: m.closes != []) open) row
    + section "new" (filter (m: m.closes == []) open) row
    + section "left out" (filter (m: m.why != null) asked) row
    + section "stays, unless it is named" (filter (m: m.held) asked) row
    + (if names != [] then "" else
      section "has holes, and nothing newer that closes them" (filter (e: e.bad != [] && !(any (x: x.name == e.name) fresh)) looked) (e: "  ${pad 27 e.name}${pad 19 e.pin.version}${some e.bad}")
      + section "nobody knows" (filter (e: e.why != null) looked) (e: "  ${pad 27 e.name}${e.why}"))
    + "${toString (length looked)} looked at, ${toString (length open)} to take\n";

  wants = questions ([(lists.wants or null)] ++ concatMap (e: e.wants) looked ++ map (m: m.day.wants or null) moves);
  wantsToTake = questions (concatMap (m: m.wants) taking);

  # one commit for all: together is how they were built and lived with
  commit = let
    line = m: "${m.name} ${m.was} → ${m.now}";
    holes = filter (m: m.closes != []) chosen;
    title = if length chosen == 1 then "${(head chosen).name}: ${(head chosen).now}" else "ika: ${toString (length chosen)} updates";
    closes = if holes == [] then [] else ["Closes holes in ${join ", " (map (m: m.name) holes)}." ""];
  in "${join "\n" ([title ""] ++ closes ++ map line chosen)}\n";

  # what comes new into a list, at its address: told are file, name, version, url and kind
  added = walk answers (ask ["take" args.kind args.url ""] (said: done ({
    inherit (args) version url;
    hash = head (lines said);
  } // {file = {type = "file";}; flat = {flat = true;};}.${args.kind} or {})));
in {
  # each of these is what is still to be asked, or else what was wanted. A name is a file, and a set a directory
  look = if wants != {} then {inherit wants;} else {
    inherit table;
    offered = join "\n" (map (m: m.name) moves);
    answers.${found} = builtins.toJSON looked;
  };
  take = if wantsToTake != {} then {wants = wantsToTake;} else {
    ready = join "\n" (map (m: m.name) ready);
    refused = join "\n" (map (m: m.why) (filter (m: m.why != null) taking));
  };
  add = if added ? wants then {wants = questions [added.wants];}
    else if added ? why then {inherit (added) why;}
    else {files = tree {${args.file} = write args.file [{inherit (args) name; inherit (added) value;}];};};

  # with the chosen moves: what the files say, and by what each is known in a derivation: its source there, or the address it is
  # fetched from
  chosen = {
    files = tree (listToAttrs (map (name: {inherit name; value = write name (taken name);}) (unique (concatMap (m: map (e: e.file) m.parts) chosen))));
    marks = join "\n" (concatMap (m: map (text: "${m.name}\t${text}") (filter (s: s != "") (concatMap (e: [e.got.value.path e.got.value.pin.url]) m.parts))) chosen);
    message = commit;
  };
  # a no is for what is offered now. What is not any more needs none
  no = let
    offered = listToAttrs (map (e: {name = e.to.url; value = null;}) fresh);
    move = find (m: m.name == only) moves;
    all = builtins.intersectAttrs offered noes // listToAttrs (map (e: {name = e.to.url; value = why;}) move.pins);
  in
    if move == null then {why = "nobody offers ${only}";}
    else {files = tree {"ika/noes.json" = "{\n${join ",\n" (map (k: "  ${builtins.toJSON k}: ${builtins.toJSON all.${k}}") (attrNames all))}\n}\n";};};
  # the pins of `only` as they were before it was taken: its own, or all that went with it from one version to the other. Told
  # are both, was and now, and old, which has the files of then
  back = let
    name = replaceStrings ["lepus/"] [""] only;
    of = file: let
      old = fromJSON (readFile "${args.old}/${file}");
      goes = n: old ? ${n} && (n == name || !(old ? ${name}) && old.${n}.version == args.was && have.${file}.${n}.version == args.now);
    in
      map (n: {name = n; value = old.${n};}) (filter goes (attrNames have.${file}));
    # what is called the same is lepus's in apple/pins.json
    changed = filter (file: pathExists "${args.old}/${file}" && (file == "apple/pins.json") == (name != only || !(any (e: e.name == name && e.file != "apple/pins.json") every))) files;
  in {files = tree (listToAttrs (map (name: {inherit name; value = write name (of name);}) changed));};
}
