//! Whether a tree of this repository holds, whoever made it: one of ika's commits with what is new, or what somebody did by
//! hand. What there is to hold is said in prove.nix, in three depths, each for who has been through the one before. It is tried
//! as a whole copy, so the one people work in is never half of something

use std::path::Path;
use std::process::Stdio;

use crate::build::{No, build, title};
use crate::world::{Fallible, HOST, Scratch, World};

/// One of git's, by its name
#[derive(Clone, PartialEq)]
pub struct Tree(String);
impl Tree {
    pub fn of(w: &World, what: &str) -> Fallible<Tree> {
        Ok(Tree(w.sure(&["git", "rev-parse", "--verify", "--end-of-options", &format!("{what}^{{tree}}")])?.trim_end().to_owned()))
    }
    /// what is committed, with the files in that directory over it, and with those as they are here
    pub fn with(w: &World, over: &Path, here: &[&str]) -> Fallible<Tree> {
        let dir = Scratch::new()?;
        let at = w.sure(&["git", "rev-parse", "--absolute-git-dir"])?;
        let git_in = |place: &Path, args: &[&str]| {
            let mut c = w.command(&[&["git", "--work-tree", "."], args].concat());
            w.hear(c.current_dir(place).env("GIT_DIR", at.trim_end()).env("GIT_INDEX_FILE", dir.join("index")))
        };
        let git = |args: &[&str]| git_in(&w.root, args);
        git(&["read-tree", "HEAD"])?;
        git(&[&["add", "--"], here].concat())?;
        git_in(over, &["add", "--ignore-removal", "."])?;
        Ok(Tree(git(&["write-tree"])?.trim_end().to_owned()))
    }
    /// its files, in a place of their own
    fn copy(&self, w: &World) -> Fallible<Scratch> {
        let dir = Scratch::new()?;
        let mut git = w.command(&["git", "archive", "--format=tar", &self.0]).stdout(Stdio::piped()).spawn()?;
        let mut tar = w.command(&["bsdtar", "xf", "-", "-C", &dir.to_string_lossy()]);
        let well = tar.stdin(git.stdout.take().ok_or("git says nothing")?).status()?.success();
        if git.wait()?.success() && well { Ok(dir) } else { Err(format!("{}: cannot be copied", self.0).into()) }
    }
}

#[derive(Clone, Copy, PartialEq, PartialOrd)]
pub enum Depth {
    Quick, // evaluated, in order, and what ika's own tests ask for
    Whole, // the system is built, and has lost nothing
    Lived, // days in virtual machines that start as it was, and go over to what is new
}
/// where it ended, and why
pub struct Stop {
    pub at: Depth,
    pub no: No,
}
/// whether it gets that far, and by what one knows it
pub fn reaches(w: &World, was: &Tree, now: &Tree, far: Depth) -> Result<Vec<String>, Stop> {
    let copies = was.copy(w).and_then(|was| Ok((was, now.copy(w)?)));
    let (was, now) = copies.map_err(|e| Stop { at: Depth::Quick, no: e.into() })?;
    let mut passed = Vec::new();
    for at in [Depth::Quick, Depth::Whole, Depth::Lived].into_iter().filter(|&at| at <= far) {
        let once = || build(w, &list(&was, &now, at));
        // of a day only a no that repeats is one
        let held = once().or_else(|no| if at == Depth::Lived { once() } else { Err(no) }).map_err(|no| Stop { at, no })?;
        passed.extend(held.iter().map(|path| title(path).to_owned()));
    }
    Ok(passed)
}
fn list(was: &Path, now: &Path, at: Depth) -> String {
    let at = match at {
        Depth::Quick => "quick",
        Depth::Whole => "whole",
        Depth::Lived => "days",
    };
    let (was, now) = (was.display(), now.display());
    format!("(import {now}/ika/prove.nix {{was = {was}; now = {now}; host = \"{HOST}\";}}).{at}")
}

/// a tree that has been through all of it. Nothing else can be committed
pub struct Lived(Tree);
impl Lived {
    pub fn through(w: &World, was: &Tree, now: Tree) -> Result<Lived, Stop> {
        reaches(w, was, &now, Depth::Lived)?;
        Ok(Lived(now))
    }
    /// this tree and no other, on top of what it was made from. Where somebody works in the same files it does not come in
    pub fn commit(self, w: &World, message: &str) -> Fallible<()> {
        let commit = w.sure(&["git", "commit-tree", &self.0.0, "-p", "HEAD", "-m", message])?;
        w.sure(&["git", "merge", "-q", "--ff-only", commit.trim_end()]).map(|_| ())
    }
}

/// what is committed next to master, or to what was before it if that is the same
pub fn by_hand(world: &World) -> Fallible<(Tree, Tree)> {
    let (now, master) = (Tree::of(world, "HEAD")?, Tree::of(world, "master")?);
    Ok((if now == master { Tree::of(world, "HEAD^")? } else { master }, now))
}
/// the days that what is here, committed or not, has not lived through
pub fn unlived(world: &World) -> Fallible<Vec<String>> {
    let was = by_hand(world)?.0.copy(world)?;
    let days = format!("toString (map (d: d.outPath) {})", list(&was, &world.root, Depth::Lived));
    let days = world.sure(&["nix", "eval", "--impure", "--raw", "--expr", &days])?;
    Ok(days.split(' ').filter(|at| !at.is_empty() && !Path::new(at).exists()).filter_map(|at| Some(at.split_once("-day-")?.1.to_owned())).collect())
}
