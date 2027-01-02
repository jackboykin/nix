//! What the makers have that is newer, as Nix sees it (default.nix): it is asked again and again, and says what it still wants
//! to know, until that is nothing

use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::time::Duration;
use std::{fs, thread};

use crate::hands::answer;
use crate::world::{Fallible, Scratch, World, reason, write_whole};

pub struct Mind<'w> {
    pub world: &'w World,
    answers: PathBuf,
}
/// what Nix has said, a file for each name
pub struct Thought(Scratch);
impl Thought {
    pub fn at(&self, name: &str) -> PathBuf {
        self.0.join("said").join(name)
    }
    /// nothing, if it has not said that
    pub fn text(&self, name: &str) -> String {
        fs::read_to_string(self.at(name)).unwrap_or_default()
    }
    pub fn lines(&self, name: &str) -> Vec<String> {
        self.text(name).lines().map(str::to_owned).collect()
    }
    /// the files it is about, as they should be
    pub fn write(&self, w: &World) -> Fallible<()> {
        match self.text("why") {
            none if none.is_empty() => copy(w, &self.at("files"), &w.root),
            why => Err(why.into()),
        }
    }
}
fn copy(w: &World, all: &Path, to: &Path) -> Fallible<()> {
    w.hear(w.command(&["cp", "-R"]).arg(all.join(".")).arg(to)).map(|_| ())
}

impl<'w> Mind<'w> {
    /// what was said less than an hour ago still holds
    pub fn new(world: &'w World) -> Fallible<Mind<'w>> {
        let answers = world.cache.join("ika/answers");
        let old = answers.metadata().and_then(|m| m.modified()).is_ok_and(|at| at.elapsed().is_ok_and(|e| e > Duration::from_hours(1)));
        if old {
            fs::remove_dir_all(&answers)?;
        }
        fs::create_dir_all(&answers)?;
        Ok(Mind { world, answers })
    }
    pub fn think(&self, what: &str, about: &[(&str, &str)]) -> Fallible<Thought> {
        let answers = self.answers.to_string_lossy();
        Ok(Thought(self.world.think("ika", what, &[&[("answers", &*answers)], about].concat())?))
    }
    /// with so many questions at a time
    pub fn know(&self, what: &str, about: &[(&str, &str)], hands: usize) -> Fallible<Thought> {
        loop {
            let thought = self.think(what, about)?;
            let Ok(wants) = fs::read_dir(thought.at("wants")) else { return Ok(thought) };
            let wants = wants.map(|one| Ok(one?.path())).collect::<Fallible<Vec<_>>>()?;
            if wants.len() > 20 {
                eprintln!("asking {}", wants.len());
            }
            let left = Mutex::new(wants.iter());
            // a question is asked once: whoever is free takes the next
            let ask = || -> Result<(), String> {
                while let Some(one) = left.lock().ok().and_then(|mut all| all.next()) {
                    self.learn(one).map_err(|e| format!("{}: {e}", one.display()))?;
                }
                Ok(())
            };
            thread::scope(|s| {
                let all: Vec<_> = (0..hands.min(wants.len())).map(|_| s.spawn(ask)).collect();
                all.into_iter().try_for_each(|one| one.join().unwrap_or(Err("one that asked broke down".to_owned())))
            })?;
        }
    }
    /// its file is called what Nix calls the answer, and has a word on each line
    fn learn(&self, question: &Path) -> Fallible<()> {
        let at = self.answers.join(question.file_name().ok_or("a question without a name")?);
        match answer(self.world, &fs::read_to_string(question)?.split('\n').collect::<Vec<_>>()) {
            Ok(said) => write_whole(&at, &said)?,
            Err(why) => write_whole(&at.with_added_extension("no"), &format!("{}\n", reason(&why.to_string())))?,
        }
        Ok(())
    }

    /// what there is of these, or of all: `table`, and `offered`, the names of all moves
    pub fn look(&self, names: &[&str]) -> Fallible<Thought> {
        let seen = self.know("look", &[("only", &names.join("\n"))], 24)?;
        // worked out once for the pins it is about
        copy(self.world, &seen.at("answers"), &self.answers)?;
        Ok(seen)
    }
}
