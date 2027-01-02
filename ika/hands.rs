//! What ika's Nix asks for, one question at a time: a list of words, the first of which says how. The answer is a text, or why
//! there is none. Nix decides everything; this only goes and looks

use std::collections::BTreeMap;
use std::fs::{self, File};
use std::path::{Path, PathBuf};
use std::process::Stdio;

use crate::world::{Fallible, Scratch, World};

pub fn answer(w: &World, question: &[&str]) -> Fallible<String> {
    match question[..] {
        ["get", url] => get(w, url, &[]),
        // as it came, if it is that: Nix would stumble over anything else
        ["json", url, ref headers @ ..] => {
            let (dir, said) = (Scratch::new()?, get(w, url, headers)?);
            fs::write(dir.join("said"), &said)?;
            w.hear(w.command(&["jq", "empty"]).arg(dir.join("said")))?;
            Ok(said)
        }
        ["links", url] => Ok(links(&get(w, url, &[])?)),
        ["leads", url] => w.sure(&["curl", "-sSIL", "-o", "/dev/null", "-w", "%{url_effective}", url]),
        ["packed", url, file] => w.sure(&["bsdtar", "xOf", &fetched(w, url)?.to_string_lossy(), file]),
        ["refs", repo, branch] => refs(w, repo, branch),
        ["age", url] => age(w, url),
        ["age", repo, tag] => {
            Ok(found(w, &format!("{repo}/commits/{tag}.atom"), &[])?.split_once("<updated>").and_then(|(_, day)| day.get(..10)).unwrap_or_default().to_owned())
        }
        ["take", kind, url, rev] => take(w, kind, url, rev),
        ["sum", how, url] => {
            let said = w.hear(w.command(&["openssl", "dgst", &format!("-{how}"), "-r"]).arg(fetched(w, url)?))?;
            Ok(said.split(' ').next().unwrap_or_default().to_owned())
        }
        ["signed", url, ref signers @ ..] => signed(w, url, signers),
        ["tagged", repo, tag, ref signers @ ..] => tagged(w, repo, tag, signers),
        ["certified", url, signer] => certified(w, url, signer),
        ["sealed", key, text, ref seals @ ..] => sealed(w, key, text, seals),
        ["attested", url, repo, who, ref bundles @ ..] => attested(w, url, repo, who, bundles),
        _ => Err(format!("nobody here knows how to answer {question:?}").into()),
    }
}

// ---- what is there

const GIT: [&str; 5] = ["git", "-c", "http.lowSpeedLimit=1", "-c", "http.lowSpeedTime=30"];
const CURL: [&str; 14] =
    ["curl", "-sSfL", "--compressed", "-A", "fetch/1", "--connect-timeout", "15", "--speed-time", "30", "--speed-limit", "1", "--retry", "5", "--"];

fn curl<'a>(more: &[&'a str], url: &'a str) -> Vec<&'a str> {
    let (last, first) = CURL.split_last().unwrap_or((&"", &[]));
    [first, more, &[last, url]].concat()
}
fn get(w: &World, url: &str, headers: &[&str]) -> Fallible<String> {
    let headers: Vec<&str> = headers.iter().flat_map(|h| ["-H", h]).collect();
    w.sure(&curl(&headers, url))
}
/// nothing, if who is asked says there is no such thing
fn found(w: &World, url: &str, more: &[&str]) -> Fallible<String> {
    let said = w.ask(&curl(more, url))?;
    match said.code {
        Some(0 | 22) => Ok(said.out),
        _ => Err(said.err.into()),
    }
}
fn get_to(w: &World, url: &str, to: &Path) -> Fallible<()> {
    w.sure(&curl(&["-o", &to.to_string_lossy()], url)).map(|_| ())
}

/// the names a page links to
fn links(page: &str) -> String {
    let small = page.to_ascii_lowercase();
    let mut all: Vec<String> = small
        .match_indices("href=")
        .filter_map(|(at, href)| {
            let rest = &page[at + href.len()..];
            let to = rest.strip_prefix('"').unwrap_or(rest).split(['"', '>', ' ', '\n']).next()?;
            Some(to.trim_end_matches('/').rsplit('/').next()?.replace("%2B", "+"))
        })
        .filter(|name| !name.is_empty())
        .collect();
    all.sort();
    all.dedup();
    all.join("\n")
}
/// The commit of that branch, or of the usual one, and then of each tag. What a signed tag points to is said after it, and is
/// what counts
fn refs(w: &World, repo: &str, branch: &str) -> Fallible<String> {
    let branch = if branch.is_empty() { "HEAD" } else { branch };
    let ask = || w.sure(&[&GIT[..], &["ls-remote", "--", repo, branch, "refs/tags/*"]].concat());
    // now and then one of them never answers
    let said = ask().or_else(|_| ask())?;
    let mut first = None;
    let mut tags = BTreeMap::new();
    for (commit, name) in said.lines().filter_map(|l| l.split_once('\t')) {
        match name.strip_prefix("refs/tags/") {
            Some(tag) => _ = tags.insert(tag.trim_end_matches("^{}"), commit),
            None => _ = first.get_or_insert(commit),
        }
    }
    let first = first.ok_or("there is no such branch")?;
    Ok(first.to_owned() + "\n" + &tags.iter().map(|(tag, commit)| format!("{commit} {tag}\n")).collect::<String>())
}
/// the day something was published
fn age(w: &World, url: &str) -> Fallible<String> {
    let said = found(w, url, &["-I"])?;
    let last = said.lines().rev().find_map(|l| l.split_once(": ").filter(|(name, _)| name.eq_ignore_ascii_case("last-modified")));
    Ok(last.and_then(|(_, day)| date(day)).unwrap_or_default())
}
/// Thu, 24 Dec 2026 14:03:04 GMT
pub fn date(said: &str) -> Option<String> {
    let mut words = said.split_whitespace().skip(1);
    let (day, month, year) = (words.next()?, words.next()?, words.next()?);
    let month = "JanFebMarAprMayJunJulAugSepOctNovDec".find(month)? / 3 + 1;
    Some(format!("{year}-{month:02}-{day:0>2}"))
}

// ---- taking it: what was checked is what is built, and nobody is asked a second time

/// What is at an address, once it was fetched
fn fetched(w: &World, url: &str) -> Fallible<PathBuf> {
    // FNV, as wide as it takes for no two to meet
    let name = url.bytes().fold(0x6c62_272e_07bb_0142_62b8_2175_6295_c58d_u128, |h, b| (h ^ u128::from(b)).wrapping_mul(0x0100_0000_0000_0000_0000_013b));
    let dir = w.cache.join("ika/fetched");
    // Nix reads a zip from its end, if it is called that
    let to = dir.join(format!("{name:032x}{}", if url.ends_with(".zip") { ".zip" } else { "" }));
    if !to.exists() {
        fs::create_dir_all(&dir)?;
        let new = Scratch::new()?;
        let new = new.join("new");
        get_to(w, url, &new)?;
        // from another disk, perhaps, and there whole or not at all
        let near = to.with_added_extension(std::process::id().to_string());
        fs::copy(&new, &near)?;
        fs::rename(near, &to)?;
    }
    Ok(to)
}
/// Puts it into the store where an evaluation will look for it, and says its hash, the date in it, and that place. Nix unpacks it,
/// so the hash is the one that it will want
fn take(w: &World, kind: &str, url: &str, rev: &str) -> Fallible<String> {
    if kind == "git" {
        return tree(w, "git", url, rev);
    }
    if kind == "nixpkgs" {
        // with all it brings along, and not without the signature of who built it
        return w.sure(&["nix-store", "-r", url]);
    }
    let file = fetched(w, url)?;
    let at = file.to_string_lossy();
    match kind {
        "flat" => {
            let hash = w.sure(&["nix", "hash", "file", &at])?;
            // a name the store does not take is fetched when it is built
            let name = url.rsplit('/').next().unwrap_or(url);
            let at = w.sure(&["nix", "store", "add", "--mode", "flat", "--name", name, &at]).unwrap_or_else(|_| at.to_string());
            Ok(format!("{}\n-\n{at}", hash.trim_end()))
        }
        "file" => tree(w, "file", &format!("file://{at}"), ""),
        "tar" => tree(w, "tarball", &format!("file://{at}"), ""),
        _ => Err(format!("{kind}: nobody here takes that").into()),
    }
}
fn tree(w: &World, kind: &str, url: &str, rev: &str) -> Fallible<String> {
    let text = r#"let
        say = builtins.getEnv;
        t = fetchTree ({type = say "TYPE"; url = say "URL";} // (if say "REV" == "" then {} else {shallow = true; rev = say "REV";}));
    in "${t.narHash}\n${t.lastModifiedDate or "-"}\n${t}""#;
    // what it had from there an hour ago may be another by now, and of a file it reads no more than fits into this
    let mut c = w.command(&["nix", "eval", "--impure", "--raw", "--tarball-ttl", "0", "--download-buffer-size", "4000000000", "--expr", text]);
    w.hear(c.env("TYPE", kind).env("URL", url).env("REV", rev))
}

// ---- who vouches for it

/// A minisign key is written out, a certificate is in keys/, by its fingerprint. Its time may have been extended since, and who
/// keeps certificates cannot lie about one that is asked for like that
fn vouched(w: &World, what: &Path, sig: &Path, signers: &[&str]) -> Fallible<()> {
    let dir = Scratch::new()?;
    for who in signers {
        if who.starts_with("RW") {
            if minisigned(w, what, sig, who, &dir)? {
                return Ok(());
            }
            continue;
        }
        let known = w.root.join(format!("keys/{who}.asc"));
        if openpgp(w, what, sig, &known)? {
            return Ok(());
        }
        let new = dir.join("new");
        for at in ["https://keys.openpgp.org/vks/v1/by-fingerprint/", "https://keyserver.ubuntu.com/pks/lookup?op=get&options=mr&search=0x"] {
            if get_to(w, &format!("{at}{who}"), &new).is_ok() && openpgp(w, what, sig, &new)? {
                fs::copy(&new, known)?;
                return Ok(());
            }
        }
    }
    Err("not signed by who signed it before".into())
}
fn openpgp(w: &World, what: &Path, sig: &Path, key: &Path) -> Fallible<bool> {
    let mut c = w.command(&["sqop", "verify"]);
    Ok(c.arg(sig).arg(key).stdin(File::open(what)?).output()?.status.success())
}
fn minisigned(w: &World, what: &Path, sig: &Path, who: &str, dir: &Path) -> Fallible<bool> {
    let sig = fs::read_to_string(sig)?;
    let (Ok(key), Ok(sig)) = (base64(w, who), base64(w, sig.lines().nth(1).unwrap_or_default())) else { return Ok(false) };
    // what is signed is the hash of it, and with this key
    if key.len() != 42 || sig.len() != 74 || !sig.starts_with(b"ED") || sig[2..10] != key[2..10] {
        return Ok(false);
    }
    let (sum, der, seal) = (dir.join("sum"), dir.join("key"), dir.join("seal"));
    fs::write(&der, [&[0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00], &key[10..]].concat())?;
    fs::write(&seal, &sig[10..])?;
    w.hear(w.command(&["openssl", "dgst", "-blake2b512", "-binary", "-out"]).arg(&sum).arg(what))?;
    let mut c = w.command(&["openssl", "pkeyutl", "-verify", "-pubin", "-keyform", "DER", "-rawin"]);
    Ok(c.arg("-inkey").arg(der).arg("-in").arg(sum).arg("-sigfile").arg(seal).output()?.status.success())
}
fn base64(w: &World, text: &str) -> Fallible<Vec<u8>> {
    let dir = Scratch::new()?;
    fs::write(dir.join("text"), text)?;
    w.hear(w.command(&["openssl", "base64", "-d", "-A", "-in"]).arg(dir.join("text")).arg("-out").arg(dir.join("bytes")))?;
    Ok(fs::read(dir.join("bytes"))?)
}

/// of the file that was taken, or of what is packed in it
fn signed(w: &World, url: &str, signers: &[&str]) -> Fallible<String> {
    let file = fetched(w, url)?;
    let dir = Scratch::new()?;
    let sig = dir.join("sig");
    for end in [".sig", ".asc", ".sign", ".minisig"] {
        // some have a page for everything
        if get_to(w, &format!("{url}{end}"), &sig).is_ok() && !fs::read(&sig)?.to_ascii_lowercase().windows(5).take(2000).any(|five| five == b"<html") {
            return vouched(w, &file, &sig, signers).map(|()| String::new());
        }
    }
    let (plain, end) = url.rsplit_once('.').unwrap_or((url, ""));
    if get_to(w, &format!("{plain}.sign"), &sig).is_ok() {
        let tar = dir.join("tar");
        let status = w.command(&[if end == "xz" { "xz" } else { "gzip" }, "-dc"]).arg(&file).stdout(File::create(&tar)?).stderr(Stdio::null()).status()?;
        if status.success() && vouched(w, &tar, &sig, signers).is_ok() {
            return Ok(String::new());
        }
    }
    Err("no longer signed".into())
}
/// says which commit the tag is for
fn tagged(w: &World, repo: &str, tag: &str, signers: &[&str]) -> Fallible<String> {
    let dir = Scratch::new()?;
    let git = |args: &[&str]| w.sure(&[&GIT[..], &["-C", &*dir.to_string_lossy()], args].concat());
    git(&["init", "-q"])?;
    git(&["fetch", "-q", "--depth=1", "--filter=tree:0", "--", repo, &format!("refs/tags/{tag}")])?;
    let all = git(&["cat-file", "tag", "FETCH_HEAD"]).map_err(|_| "no longer signed")?;
    let (said, sig) = all.split_at(all.find("-----BEGIN PGP SIGNATURE-----").ok_or("no longer signed")?);
    if !said.lines().any(|l| l.strip_prefix("tag ") == Some(tag)) {
        return Err("no longer signed".into());
    }
    let (what, seal) = (dir.join("said"), dir.join("sig"));
    fs::write(&what, said)?;
    fs::write(&seal, sig)?;
    vouched(w, &what, &seal, signers)?;
    Ok(said.lines().find_map(|l| l.strip_prefix("object ")).ok_or("the tag is for nothing")?.to_owned())
}
/// what is at that address, if what is beside it says that it is theirs
fn certified(w: &World, url: &str, signer: &str) -> Fallible<String> {
    let dir = Scratch::new()?;
    let (told, sig) = (dir.join("told"), dir.join("sig"));
    get_to(w, url, &told)?;
    get_to(w, &format!("{url}.sig"), &sig)?;
    if openpgp(w, &told, &sig, &w.root.join(format!("keys/{signer}.asc")))? { Ok(fs::read_to_string(told)?) } else { Err("no longer signed".into()) }
}
/// whether one of these is their seal on that text
fn sealed(w: &World, key: &str, text: &str, seals: &[&str]) -> Fallible<String> {
    let dir = Scratch::new()?;
    let (said, seal) = (dir.join("said"), dir.join("seal"));
    fs::write(&said, text)?;
    for one in seals {
        fs::write(&seal, base64(w, one)?)?;
        if w.command(&["openssl", "dgst", "-sha256", "-verify", &format!("keys/{key}.pem"), "-signature"]).arg(&seal).arg(&said).output()?.status.success() {
            return Ok(String::new());
        }
    }
    Err("no longer signed".into())
}
/// whether GitHub says in one of these that it was made in that repository, by whom it should be
fn attested(w: &World, url: &str, repo: &str, who: &str, bundles: &[&str]) -> Fallible<String> {
    let dir = Scratch::new()?;
    let told = dir.join("told.jsonl");
    fs::write(&told, bundles.join("\n"))?;
    let mut c = w.command(&["gh", "attestation", "verify", "--repo", repo, "--cert-identity", who, "--bundle"]);
    w.hear(c.arg(told).arg(fetched(w, url)?).env("GH_CONFIG_DIR", &*dir).env("GH_TOKEN", "none"))
}
