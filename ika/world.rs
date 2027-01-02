//! What is outside of us: this repository, programs, and how much of the machine is left

use std::error::Error;
use std::io::{self, Read};
use std::ops::Deref;
use std::os::unix::fs::DirBuilderExt;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::mpsc::Sender;
use std::{env, fs, process, thread};

/// which of the two we are on
pub const HOST: &str = if cfg!(target_os = "macos") { "lepus" } else { "orion" };

pub type Fallible<T> = Result<T, Box<dyn Error>>;

#[derive(Clone)]
pub struct World {
    pub root: PathBuf,  // this repository: the one we are in, or else the one at home
    pub cache: PathBuf, // ~/.cache/scri
    pub cores: usize,
}
impl World {
    pub fn here() -> Fallible<World> {
        let user = env::home_dir().ok_or("nobody's home is known")?;
        let (home, at) = (user.join("scri"), env::current_dir()?);
        let root = at.ancestors().find(|dir| dir.join("hosts.nix").exists()).unwrap_or(&home).to_owned();
        Ok(World { root, cache: user.join(".cache/scri"), cores: thread::available_parallelism()?.get() })
    }
    /// to be run in this repository
    pub fn command<S: AsRef<str>>(&self, argv: &[S]) -> Command {
        let mut c = Command::new(argv[0].as_ref());
        c.args(argv[1..].iter().map(AsRef::as_ref)).current_dir(&self.root).stdin(Stdio::null()).env("GIT_TERMINAL_PROMPT", "0");
        c
    }
    /// waits for what it says. That it did not do well is for whoever asked to look at
    pub fn ask<S: AsRef<str>>(&self, argv: &[S]) -> Fallible<Said> {
        let o = self.command(argv).output().map_err(|e| format!("{}: {e}", argv[0].as_ref()))?;
        Ok(Said { well: o.status.success(), code: o.status.code(), out: text(o.stdout), err: text(o.stderr) })
    }
    /// what it says, if it did well, and else why not
    pub fn sure<S: AsRef<str>>(&self, argv: &[S]) -> Fallible<String> {
        self.hear(&mut self.command(argv))
    }
    /// what Nix makes of this file, or of that in it, with what it is told: a directory, and in it a file for each name
    pub fn think(&self, file: &str, what: &str, about: &[(&str, &str)]) -> Fallible<Scratch> {
        let dir = Scratch::new()?;
        let mut c = self.command(&["nix", "eval", "--impure", "--file", file, what]);
        c.args(about.iter().flat_map(|(name, text)| ["--argstr", name, text])).arg("--write-to").arg(dir.join("said"));
        self.hear(&mut c)?;
        Ok(dir)
    }
    pub fn hear(&self, command: &mut Command) -> Fallible<String> {
        let name = command.get_program().to_string_lossy().into_owned();
        let o = command.output().map_err(|e| format!("{name}: {e}"))?;
        if o.status.success() {
            return Ok(text(o.stdout));
        }
        let err = text(o.stderr);
        Err(if err.trim().is_empty() { format!("{name}: {}", o.status) } else { err.trim_end().to_owned() }.into())
    }
}

pub struct Said {
    pub well: bool,
    pub code: Option<i32>,
    pub out: String,
    pub err: String,
}
/// of all that Nix, or another, says when something went wrong: what did
pub fn reason(said: &str) -> &str {
    said.lines().rev().find_map(|l| l.trim_start().strip_prefix("error:")).unwrap_or(said).trim()
}
fn text(bytes: Vec<u8>) -> String {
    String::from_utf8_lossy(&bytes).into_owned()
}

/// One that runs beside us, and ends when nobody holds it any more
pub struct Program(Child);
impl Program {
    /// Once it has closed what it writes to, `told` gets `who`, and what it said there
    pub fn start<T: Send + 'static>(mut command: Command, who: T, told: Sender<(T, String, String)>) -> io::Result<Program> {
        let mut child = command.stdout(Stdio::piped()).stderr(Stdio::piped()).spawn()?;
        let (out, err) = (child.stdout.take(), child.stderr.take());
        thread::spawn(move || {
            let out = thread::spawn(|| all(out));
            let err = all(err);
            // nobody may be there to hear it
            _ = told.send((who, out.join().unwrap_or_default(), err));
        });
        Ok(Program(child))
    }
    pub fn did_well(mut self) -> bool {
        self.0.wait().is_ok_and(|s| s.success())
    }
}
impl Drop for Program {
    fn drop(&mut self) {
        _ = self.0.kill();
        _ = self.0.wait();
    }
}
fn all(from: Option<impl Read>) -> String {
    let mut bytes = Vec::new();
    _ = from.map(|mut f| f.read_to_end(&mut bytes));
    text(bytes)
}

/// A directory that is there as long as we are
pub struct Scratch(PathBuf);
impl Scratch {
    pub fn new() -> Fallible<Scratch> {
        static MANY: AtomicUsize = AtomicUsize::new(0);
        let dir = env::temp_dir().join(format!("ika.{}.{}", process::id(), MANY.fetch_add(1, Ordering::Relaxed)));
        fs::DirBuilder::new().mode(0o700).create(&dir)?;
        Ok(Scratch(dir))
    }
}
impl Deref for Scratch {
    type Target = Path;
    fn deref(&self) -> &Path {
        &self.0
    }
}
impl Drop for Scratch {
    fn drop(&mut self) {
        _ = fs::remove_dir_all(&self.0);
    }
}

/// there whole, or as it was
pub fn write_whole(to: &Path, text: &str) -> io::Result<()> {
    let new = to.with_added_extension("new");
    fs::write(&new, text)?;
    fs::rename(new, to)
}

/// GB of memory that builds can have. A Mac doesn't say, and has enough
pub fn room() -> f64 {
    fs::read_to_string("/proc/meminfo").ok().and_then(|m| unheld(&m)).unwrap_or(f64::INFINITY)
}
/// All but what programs hold, in memory or swapped out, and 2 GB for the kernel. The rest is caches, which the kernel empties when
/// memory is short. MemAvailable leaves out those that it can't name
pub fn unheld(meminfo: &str) -> Option<f64> {
    let kb = |name| after(meminfo, name);
    let held = kb("AnonPages:")? + kb("Shmem:")? + kb("PageTables:")? + kb("KernelStack:")? + kb("SwapTotal:")? - kb("SwapFree:")?;
    Some((kb("MemTotal:")? - held) / f64::from(1 << 20) - 2.0)
}
/// One program that runs away takes 30 GB in 40 seconds
pub fn full() -> Result<(), String> {
    let many = fs::read_to_string("/sys/fs/cgroup/nix.slice/nix-daemon.slice/pids.current").ok().and_then(|n| after(&n, "")).unwrap_or(0.0);
    match room() {
        left if left < 4.0 || many > 2500.0 => Err(format!("stopped: {left:.1} GB of memory were left, and {many} programs ran")),
        _ => Ok(()),
    }
}
fn after(text: &str, name: &str) -> Option<f64> {
    text.split_once(name)?.1.split_whitespace().next()?.parse().ok()
}
