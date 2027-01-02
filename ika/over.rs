//! Goes over to what this repository says this machine is

use std::process::Stdio;
use std::{fs, thread};

use crate::build::build;
use crate::prove::unlived;
use crate::world::{Fallible, HOST, World};

const PROFILE: &str = "/nix/var/nix/profiles/system";

/// `switch`, `boot`: at the next start, or `test`: until then
pub fn over(w: &World, way: &str) -> Fallible<()> {
    // that takes as long as a small build, so it goes on beside it
    let (new, unlived) = thread::scope(|s| {
        let days = s.spawn(|| unlived(w).map_err(|e| e.to_string()));
        (build(w, &format!("[(import {}).{HOST}.config.system.build.toplevel]", w.root.display())), days.join())
    });
    let new = new.map_err(|no| no.to_string())?.concat();
    see(w, &["nix", "store", "diff-closures", "/run/current-system", &new])?;
    for door in doors(&new) {
        println!("new: {door}");
    }
    match unlived {
        Ok(Ok(days)) if days.is_empty() => {}
        Ok(Ok(days)) => println!("it has not lived through {}", days.join(" ")),
        _ => println!("nobody knows if it has lived"),
    }
    let remember = ["nix-env", "-p", PROFILE, "--set", &new];
    if HOST == "lepus" {
        if way != "switch" {
            return Err("a Mac only goes over at once: ika switch".into());
        }
        see(w, &[&["sudo"], &remember[..]].concat())?;
        return see(w, &["sudo", &format!("{new}/activate")]);
    }
    if way != "test" {
        see(w, &[&["run0"], &remember[..]].concat())?;
    }
    see(w, &["run0", &format!("{new}/bin/switch-to-configuration"), way])
}
/// Who can do what only root can, or is let in from outside, and was not before. Each system says that of itself
fn doors(new: &str) -> Vec<String> {
    let all = |at: &str| fs::read_to_string(format!("{at}/doors"));
    // one from before they did says nothing
    all(PROFILE).and_then(|old| Ok(added(&old, &all(new)?))).unwrap_or_default()
}
pub fn added(old: &str, new: &str) -> Vec<String> {
    new.lines().filter(|d| !old.lines().any(|o| o == *d)).map(str::to_owned).collect()
}
/// where who sits here sees it, and can answer
fn see(w: &World, argv: &[&str]) -> Fallible<()> {
    let status = w.command(argv).stdin(Stdio::inherit()).status().map_err(|e| format!("{}: {e}", argv[0]))?;
    if status.success() { Ok(()) } else { Err(format!("{}: {status}", argv.join(" ")).into()) }
}
