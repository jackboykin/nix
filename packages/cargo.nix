# cargo may not fetch anything, so all that a lock file names is there beforehand
{
  kit,
  file,
}: let
  inherit (builtins) attrValues concatStringsSep filter listToAttrs map match readFile;
in
  {
    lock,
    git ? {}, # where each crate is that its makers take from git
  }: let
    locked = (fromTOML (readFile lock)).package;
    # what each is called, its hash, and where it is
    crates = map (c: "${c.name}-${c.version} ${c.checksum} ${file "https://static.crates.io/crates/${c.name}/${c.name}-${c.version}.crate" "sha256:${c.checksum}"}\n") (filter (c: c ? checksum) locked);
    # cargo looks for these where the lock file says. What they have of their workspace is only for who works on them
    given = filter (c: git ? ${c.name} && match "git.*" (c.source or "") != null) locked;
    place = c: "cp -r ${git.${c.name}} /build/vendor/${c.name}; chmod -R u+w /build/vendor/${c.name}; sed -i '/^\\[lints]$/{N;d}' /build/vendor/${c.name}/Cargo.toml; echo '{\"files\":{}}' >/build/vendor/${c.name}/.cargo-checksum.json\n";
    instead = c: let
      from = match "git\\+([^?]*)[?](branch|rev|tag)=([^#]*)#.*" c.source;
      at = builtins.elemAt from;
    in {
      name = at 0 + at 2;
      value = ''printf '[source."git+${at 0}?${at 1}=${at 2}"]\ngit = "${at 0}"\n${at 1} = "${at 2}"\nreplace-with = "here"\n' >>/build/.cargo/config.toml'' + "\n";
    };
  in
    ''
      mkdir -p /build/vendor /build/.cargo
      [ -e Cargo.lock ] || cp ${lock} Cargo.lock
      while read -r name sum from; do
        tar xzf $from -C /build/vendor
        echo "{\"files\":{},\"package\":\"$sum\"}" >/build/vendor/$name/.cargo-checksum.json
      done <${kit.written "crates" (concatStringsSep "" crates)}
      printf '[source.crates-io]\nreplace-with = "here"\n[source.here]\ndirectory = "/build/vendor"\n' >/build/.cargo/config.toml
    ''
    + concatStringsSep "" (map place given ++ attrValues (listToAttrs (map instead given)))
