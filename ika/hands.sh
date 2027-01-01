# What ika's Nix has done for it, each asked for as a line of shell. Its answer is what it says, or that it fails and why
keep=${XDG_CACHE_HOME:-$HOME/.cache}/ika
get() { curl -sSfL --compressed -A fetch/1 --connect-timeout 15 --speed-time 30 --speed-limit 1 --retry 3 "$@"; }
json() { get "$@" | jq -c .; }
# the names a page links to, and the addresses SourceForge has of a project
links() { get "$1" | grep -oiE 'href="?[^"> ]+' | sed -E 's/^[^=]*="?//; s|/+$||; s|.*/||; s/%2B/+/g' | sort -u; }
forge() { get "https://sourceforge.net/projects/$1/rss" | grep -oE '<link>[^<]+/download' | sed 's|.*/files/||; s|/download$||'; }
# refs REPOSITORY BRANCH: the commit of that, or of the usual one, and then of each tag. What a signed tag points to is said
# after it, and is what counts
refs() {
  GIT_TERMINAL_PROMPT=0 git ls-remote "$1" "${2:-HEAD}" 'refs/tags/*' | awk '
    !/refs\/tags\// {if (!branch++) print $1; next}
    {name = substr($2, 11); sub(/\^\{\}$/, "", name); at[name] = $1}
    END {for (name in at) print at[name], name}'
}
# the day something was published: URL, or REPOSITORY TAG
age() {
  if [ $# = 2 ]; then get "$1/commits/$2.atom" | sed -n 's/.*<updated>\([0-9-]*\)T.*/\1/p' | head -n 1
  else get -I "$1" | tr -d '\r' | awk 'tolower($1) == "last-modified:" {d = sprintf("%s-%02d-%s", $5, (index("JanFebMarAprMayJunJulAugSepOctNovDec", $4) + 2) / 3, $3)} END {print d}'; fi
}

# take KIND URL [COMMIT]: gets it once, puts it into the store where an evaluation will look for it, and says its hash, the
# date in it, and that place. So what was checked is what is built, and nobody is asked a second time
file() { echo "$keep/$(printf %s "$1" | git hash-object --stdin)"; }
take() {
  f=$(file "$2")
  [ "$1" = git ] || [ -s "$f" ] || { get -o "$f.$$" "$2" && mv "$f.$$" "$f"; } || return
  case $1 in
    git) nix eval --impure --raw --expr "let t = fetchTree {type = \"git\"; shallow = true; url = \"$2\"; rev = \"$3\";}; in \"\${t.narHash}\n\${t.lastModifiedDate}\n\${t}\"" ;;
    flat) nix hash file "$f"; echo -; nix store add --mode flat --name "$(basename "$2")" "$f" 2>/dev/null || echo "$f" ;;
    file) nix hash path "$f"; echo -; nix store add --name source "$f" ;;
    *)
      d=$(mktemp -d) && bsdtar xf "$f" -C "$d" || return
      # one directory in it is only what it is packed in
      at=$d/$(ls -A "$d" | head -n 1); [ "$(ls -A "$d" | wc -l)" -eq 1 ] && [ -d "$at" ] || at=$d
      nix hash path "$at" && TZ=UTC date -r "$at" +%Y%m%d%H%M%S && nix store add --name source "$at" ;;
  esac
}

# vouched FILE SIGNATURE SIGNER...: a minisign key is written out, a certificate is in keys/, by its fingerprint. Its time
# may have been extended since, and who keeps certificates cannot lie about one that is asked for like that
vouched() (
  what=$1 sig=$2 d=$(mktemp -d); shift 2
  for who; do
    case $who in
      RW*)
        printf %s "$who" | base64 -d | tail -c 32 >"$d/who"; sed -n 2p "$sig" | base64 -d >"$d/sig"
        { printf '302a300506032b6570032100' | xxd -r -p; cat "$d/who"; } >"$d/key"; tail -c 64 "$d/sig" >"$d/seal"
        openssl dgst -blake2b512 -binary "$what" >"$d/sum"
        [ "$(head -c 2 "$d/sig")" = ED ] && openssl pkeyutl -verify -pubin -keyform DER -inkey "$d/key" -rawin -in "$d/sum" -sigfile "$d/seal" >/dev/null 2>&1 && exit ;;
      *)
        sqop verify "$sig" "keys/$who.asc" <"$what" >/dev/null 2>&1 && exit
        for at in "https://keys.openpgp.org/vks/v1/by-fingerprint/$who" "https://keyserver.ubuntu.com/pks/lookup?op=get&options=mr&search=0x$who"; do
          get -o "$d/new" "$at" 2>/dev/null && sqop verify "$sig" "$d/new" <"$what" >/dev/null 2>&1 && cp "$d/new" "keys/$who.asc" && exit
        done ;;
    esac
  done
  echo "not signed by who signed it before" >&2; exit 1
)
# signed URL SIGNER...: of the file that was taken, or of what is packed in it
signed() {
  f=$(file "$1") url=$1 d=$(mktemp -d); shift
  for end in .sig .asc .sign .minisig; do
    get -o "$d/sig" "$url$end" 2>/dev/null && ! head -c 2000 "$d/sig" | grep -qi '<html' || continue
    vouched "$f" "$d/sig" "$@"; return
  done
  get -o "$d/sig" "${url%.*}.sign" 2>/dev/null && case $url in *.xz) xz -dc "$f" ;; *) gzip -dc "$f" ;; esac >"$d/tar" && vouched "$d/tar" "$d/sig" "$@" && return
  echo "no longer signed" >&2; return 1
}
# tagged REPOSITORY TAG SIGNER...: says which commit the tag is for
tagged() {
  d=$(mktemp -d) tag=$2
  git init -q "$d" && git -C "$d" fetch -q --depth=1 --filter=tree:0 "$1" "refs/tags/$2" && git -C "$d" cat-file tag FETCH_HEAD 2>/dev/null |
    awk -v d="$d" '/^-----BEGIN PGP SIGNATURE-----/ {on = 1} {print >(d (on ? "/sig" : "/said"))}'
  [ -s "$d/sig" ] && grep -qxF "tag $tag" "$d/said" || { echo "no longer signed" >&2; return 1; }
  shift 2; vouched "$d/said" "$d/sig" "$@" && sed -n 's/^object //p' "$d/said"
}
# GitHub says which workflow of a repository made a file: WORKFLOW URL
attested() {
  f=$(file "$2") d=$(mktemp -d) repo=$(echo "$1" | cut -d/ -f1,2)
  get "https://api.github.com/repos/$repo/attestations/sha256:$(openssl dgst -sha256 -r "$f" | cut -d' ' -f1)" | jq -c '.attestations[].bundle' >"$d/told.jsonl" &&
    GH_CONFIG_DIR=$d GH_TOKEN=none gh attestation verify "$f" --bundle "$d/told.jsonl" --repo "$repo" --cert-identity "https://github.com/$1" >/dev/null
}
# npm signs a name, a version and a hash, and Anthropic a list of hashes: VERSION URL
npm() {
  f=$(file "$2") d=$(mktemp -d) name=${2#https://registry.npmjs.org/}; name=${name%%/-/*}
  get "https://registry.npmjs.org/$name/$1" >"$d/told" && sum=sha512-$(openssl dgst -sha512 -binary "$f" | base64 | tr -d '\n') && [ "$(jq -r .dist.integrity "$d/told")" = "$sum" ] || return
  printf %s "$name@$1:$sum" >"$d/said"
  for s in $(jq -r '.dist.signatures[].sig' "$d/told"); do printf %s "$s" | base64 -d >"$d/sig"; openssl dgst -sha256 -verify keys/npm-registry.pem -signature "$d/sig" "$d/said" >/dev/null && return; done
  return 1
}
anthropic() {
  f=$(file "$2") d=$(mktemp -d) system=$(dirname "$2")
  get -o "$d/told" "${system%/*}/manifest.json" && get -o "$d/sig" "${system%/*}/manifest.json.sig" && sqop verify "$d/sig" keys/anthropic.asc <"$d/told" >/dev/null &&
    [ "$(jq -r --arg s "${system##*/}" '.version, .platforms[$s].checksum' "$d/told" | tr '\n' ' ')" = "$1 $(openssl dgst -sha256 -r "$f" | cut -d' ' -f1) " ]
}

# one question: what Nix calls it, and the line. Its answer, or why there is none, goes to $answers under that name
k=$answers/${1%% *}
if (eval "${1#* }") >"$k.$$" 2>"$k.no" </dev/null; then mv "$k.$$" "$k"; rm "$k.no"; else rm "$k.$$"; fi
