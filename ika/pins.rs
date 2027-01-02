//! Pins that somebody decides about: not this one, back to the one before, or one more

use std::fs;

use crate::look::Mind;
use crate::world::{Fallible, Scratch, World};

/// where pins are, and what goes with them
const PINS: [&str; 2] = ["apple/pins.json", "packages/sources"];
pub const BESIDE: [&str; 2] = ["ika/noes.json", "keys"];

/// whoever has changed pins by hand has not said yet what is to become of them
pub fn untouched(w: &World) -> Fallible<()> {
    let said = w.ask(&[&["git", "diff", "--quiet", "HEAD", "--"], &PINS[..]].concat())?;
    if said.well { Ok(()) } else { Err("there are pins here that are not committed".into()) }
}

/// Not this one, and why: written down by its address, so that it ends when its makers have another
pub fn no(mind: &Mind, name: &str, why: &str) -> Fallible<()> {
    eprintln!("without {name}: {why}");
    mind.think("no", &[("only", name), ("why", why)])?.write(mind.world)
}
pub fn commit_noes(w: &World) -> Fallible<()> {
    if !w.ask(&[&["git", "diff", "--quiet", "HEAD", "--"], &BESIDE[..]].concat())?.well {
        w.sure(&[&["git", "commit", "-q", "-m", "ika: what does not go, and why", "--"], &BESIDE[..]].concat())?;
    }
    Ok(())
}

/// what somebody says no to. If it is taken already, it goes back to the one before
pub fn refuse(w: &World, name: &str, why: &str) -> Fallible<()> {
    untouched(w)?;
    let mind = Mind::new(w)?;
    let taken = !mind.look(&[])?.lines("offered").iter().any(|m| m == name);
    if taken {
        back(&mind, name)?;
        mind.look(&[])?;
    }
    no(&mind, name, why)?;
    let amend: &[&str] = if taken { &["--amend"] } else { &[] };
    w.sure(&[&["git", "commit", "-q"], amend, &["-m", &format!("ika: not this {name}"), "-m", why, "--", "ika/noes.json"]].concat()).map(|_| ())
}
/// as it was before it was taken
fn back(mind: &Mind, name: &str) -> Fallible<()> {
    let w = mind.world;
    let log = w.sure(&[&["git", "log", "--format=%H%n%B%x00", "-F", "--grep", &format!("{name} "), "--"], &PINS[..]].concat())?;
    // NAME WAS → NOW, in what a commit of ours says
    let found = log.split('\0').find_map(|c| {
        let (commit, body) = c.trim_start().split_once('\n')?;
        let (was, now) = body.lines().find_map(|l| l.strip_prefix(name)?.strip_prefix(' ')?.split_once(" → "))?;
        Some((format!("{commit}^"), commit, was, now))
    });
    let (before, commit, was, now) = found.ok_or_else(|| format!("nobody offers {name}"))?;

    let old = Scratch::new()?;
    for file in w.sure(&[&["git", "diff", "--name-only", &before, commit, "--"], &PINS[..]].concat())?.lines() {
        fs::create_dir_all(old.join(file).parent().unwrap_or(&old))?;
        fs::write(old.join(file), w.sure(&["git", "show", &format!("{before}:{file}")])?)?;
    }
    mind.think("back", &[("only", name), ("was", was), ("now", now), ("old", &old.to_string_lossy())])?.write(w)?;
    w.sure(&[&["git", "commit", "-q", "-m", &format!("ika: not this {name}"), "--"], &PINS[..]].concat()).map(|_| ())
}

/// where something new comes from, into that list of packages/sources
pub fn add(w: &World, file: &str, name: &str, version: &str, url: &str, kind: &str) -> Fallible<()> {
    let file = format!("packages/sources/{file}.json");
    Mind::new(w)?.know("add", &[("file", &file), ("name", name), ("version", version), ("url", url), ("kind", kind)], 1)?.write(w)
}
