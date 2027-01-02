//! Takes what is new: all that holds together. What does not go is left out until its makers have another

use std::collections::BTreeSet;
use std::{fs, io};

use crate::build::{Failed, No};
use crate::look::Mind;
use crate::pins::{BESIDE, commit_noes, no, untouched};
use crate::prove::{Depth, Lived, Stop, Tree, reaches};
use crate::world::{Fallible, World};

pub fn up(w: &World, names: &[&str]) -> Fallible<String> {
    untouched(w)?;
    let mind = Mind::new(w)?;
    eprint!("{}", mind.look(names)?.text("table"));
    let seen = mind.know("take", &[("only", &names.join("\n"))], 6)?;
    for why in seen.lines("refused") {
        eprintln!("not now: {why}");
    }
    let taken = Round { mind: &mind, was: Tree::of(w, "HEAD")? }.through(seen.lines("ready"))?;
    commit_noes(w)?;
    // it is in the store by now
    _ = fs::remove_dir_all(w.cache.join("ika/fetched"));
    Ok(format!("taken: {}\n", taken.join(" ")))
}

/// Moves that are fetched and vouched for, as Nix says it: what this repository is with them, how that is called, and what a
/// derivation says that has one of them in it
struct Offer {
    tree: Tree,
    message: String,
    marks: Vec<(String, String)>,
}
impl Offer {
    fn of(mind: &Mind, moves: &[String]) -> Fallible<Offer> {
        let chosen = mind.think("chosen", &[("set", &moves.join("\n"))])?;
        let marks: Vec<_> = chosen.lines("marks").iter().filter_map(|l| l.split_once('\t')).map(|(name, mark)| (name.to_owned(), mark.to_owned())).collect();
        if let Some(lost) = moves.iter().find(|m| !marks.iter().any(|(name, _)| name == *m)) {
            return Err(format!("{lost}: was not fetched").into());
        }
        Ok(Offer { tree: Tree::with(mind.world, &chosen.at("files"), &BESIDE)?, message: chosen.text("message"), marks })
    }
    /// Who is in it; or else who is in the nearest of what it is made with, so that it is one of them
    fn blame(&self, failed: &Failed) -> io::Result<(BTreeSet<&String>, bool)> {
        let mut seen = BTreeSet::new();
        let mut level = BTreeSet::from([failed.drv.clone()]);
        while !level.is_empty() {
            let texts = level.iter().map(fs::read_to_string).collect::<Result<Vec<_>, _>>()?;
            let who: BTreeSet<_> = self.marks.iter().filter(|(_, mark)| texts.iter().any(|t| t.contains(mark))).map(|(name, _)| name).collect();
            if !who.is_empty() {
                return Ok((who, seen.is_empty()));
            }
            seen.append(&mut level);
            let made_with = texts.iter().flat_map(|t| t.split('"')).filter(|t| t.starts_with("/nix/store/") && t.ends_with(".drv"));
            level = made_with.filter(|d| !seen.contains(*d)).map(str::to_owned).collect();
        }
        Ok((BTreeSet::new(), false))
    }
}

struct Round<'a> {
    mind: &'a Mind<'a>,
    was: Tree, // as it is, without anything new
}
impl Round<'_> {
    /// the most of them that hold together, committed
    fn through(&self, mut good: Vec<String>) -> Fallible<Vec<String>> {
        let w = self.mind.world;
        while !good.is_empty() {
            let offer = Offer::of(self.mind, &good)?;
            good = match Lived::through(w, &self.was, offer.tree.clone()) {
                Ok(lived) => {
                    // what is beside the pins is here already
                    w.sure(&[&["git", "add", "--"], &BESIDE[..]].concat())?;
                    lived.commit(w, &offer.message)?;
                    break;
                }
                Err(Stop { at, no: No::Nowhere(_) }) => self.sift(Vec::new(), &good, at)?,
                Err(Stop { at, no: No::Failed { steps, .. } }) => self.let_go(good, &offer, &steps, at)?,
                Err(Stop { no: No::Fault(e), .. }) => return Err(e),
            }
        }
        Ok(good)
    }
    /// Of these, all that get that far together with those that did already. It halves
    fn sift(&self, good: Vec<String>, new: &[String], far: Depth) -> Fallible<Vec<String>> {
        let both = [&good, new].concat();
        match (reaches(self.mind.world, &self.was, &Offer::of(self.mind, &both)?.tree, far), new) {
            (Ok(()), _) => Ok(both),
            (Err(Stop { no: No::Fault(e), .. }), _) => Err(e),
            (Err(why), [one]) => {
                no(self.mind, one, &why.no.title())?;
                Ok(good)
            }
            (Err(_), _) => {
                let (first, second) = new.split_at(new.len() / 2);
                let good = self.sift(good, first, far)?;
                self.sift(good, second, far)
            }
        }
    }
    /// without who is to blame
    fn let_go(&self, good: Vec<String>, offer: &Offer, steps: &[Failed], at: Depth) -> Fallible<Vec<String>> {
        let (mut theirs, mut near) = (BTreeSet::new(), BTreeSet::new());
        for step in steps {
            let (who, in_it) = offer.blame(step)?;
            for m in who {
                if !in_it {
                    near.insert(m);
                } else if theirs.insert(m) {
                    no(self.mind, m, &format!("does not build: {}", step.title()))?;
                }
            }
        }
        if !theirs.is_empty() {
            return Ok(good.into_iter().filter(|m| !theirs.contains(m)).collect());
        }
        // nobody is to blame for what fails without anything new
        eprintln!("looking whether it holds as it is, without anything new");
        if let Err(stop) = reaches(self.mind.world, &self.was, &self.was, at) {
            return Err(format!("nothing taken: without anything new it is the same: {}", stop.no).into());
        }
        let (near, rest): (Vec<String>, Vec<String>) = good.into_iter().partition(|m| near.contains(m));
        if near.is_empty() {
            return Err("nothing taken: it fails, and nothing new is to blame".into());
        }
        eprintln!("one of these is to blame: {}", near.join(" "));
        self.sift(rest, &near, at)
    }
}
