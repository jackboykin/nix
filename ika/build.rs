//! Builds what was asked for, one of us at a time for all checkouts. Nix would take what can be built by name; here what the
//! longest chain waits for comes first, and gets the whole machine (--cores). The rest get a quarter and step back.
//! A file of Qt or KDE can take 1 GB, a program in Rust 5, and when memory runs out it is the apps of who sits here that
//! get killed, not the build. So nothing new begins while little is left, and all of it stops before nothing is.
//!
//! The order is in the types. Who has a `Turn` may evaluate, that gives a `Plan`, and only a plan can be built. In it a step
//! is in one place at a time, and moves: `Blocked`, `Ready`, `Running`, and then it is gone, or `Failed`

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::error::Error;
use std::fmt::{self, Display};
use std::fs::{self, File, TryLockError};
use std::sync::mpsc::{Receiver, RecvTimeoutError, Sender, channel};
use std::thread::sleep;
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use crate::world::{Fallible, Program, World, full, reason, room, write_whole};

/// a list of derivations, in Nix, and where each of them is
pub fn build(w: &World, all: &str) -> Result<Vec<String>, No> {
    let turn = Turn::take(w)?;
    turn.evaluate(all)??.build()?
}
pub enum No {
    Nowhere(String), // it cannot even be evaluated, and this is what Nix said
    Failed { steps: Vec<Failed>, waiting: usize },
    Fault(Box<dyn Error>), // that says nothing of what was to be built
}
impl From<Box<dyn Error>> for No {
    fn from(e: Box<dyn Error>) -> No {
        No::Fault(e)
    }
}
impl No {
    /// in a line
    pub fn title(&self) -> String {
        match self {
            No::Nowhere(said) => format!("cannot be evaluated: {}", upto(reason(said), 160)),
            No::Failed { steps, .. } => format!("does not build: {}", steps.iter().map(Failed::title).collect::<Vec<_>>().join(" ")),
            No::Fault(e) => e.to_string(),
        }
    }
}
impl Display for No {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            No::Nowhere(said) => write!(f, "cannot be evaluated:\n{}", &said[said.ceil_char_boundary(said.len().saturating_sub(1500))..]),
            No::Failed { steps, waiting } => {
                write!(f, "{} failed, {waiting} wait for them", steps.len())?;
                for step in steps {
                    write!(f, "\n\nfailed: {}", step.drv)?;
                    for line in excerpt(&step.log) {
                        write!(f, "\n   {}", upto(line, 230))?;
                    }
                }
                Ok(())
            }
            No::Fault(e) => write!(f, "{e}"),
        }
    }
}
fn upto(text: &str, size: usize) -> &str {
    &text[..text.floor_char_boundary(size)]
}

/// The machine is ours, until this is let go of
struct Turn<'w> {
    world: &'w World,
    _lock: File,
}
impl Turn<'_> {
    fn take(world: &World) -> Fallible<Turn<'_>> {
        let lock = File::options().create(true).append(true).open("/tmp/scri-build.lock")?;
        match lock.try_lock() {
            Ok(()) => {}
            Err(TryLockError::WouldBlock) => {
                eprintln!("something else is being built: waiting for our turn");
                lock.lock()?;
            }
            Err(TryLockError::Error(e)) => return Err(e.into()),
        }
        if cfg!(target_os = "macos") {
            // a Mac that nobody touches goes to sleep, and the build with it. This ends with us
            world.command(&["/usr/bin/caffeinate", "-is", "-w", &std::process::id().to_string()]).spawn()?;
        }
        while room() < 14.0 {
            sleep(Duration::from_secs(5));
        }
        Ok(Turn { world, _lock: lock })
    }

    /// A list of derivations. This can build too, so it is watched as well
    fn evaluate(&self, all: &str) -> Fallible<Result<Plan<'_>, No>> {
        let w = self.world;
        // Nix's nightly cleanup keeps what a recipe that is held on to has built, so hold on to them, all at once
        let held = w.cache.join("kept").join(w.root.file_name().unwrap_or_default());
        fs::create_dir_all(&held)?;
        let root = held.join(SystemTime::now().duration_since(UNIX_EPOCH)?.as_secs().to_string());
        let mut command = w.command(&["nix-instantiate", "-E", all, "--indirect", "-j", "1", "--cores", &(w.cores / 2).to_string()]);
        command.arg("--add-root").arg(root);

        let (told, hear) = channel();
        let program = Program::start(command, (), told)?;
        let ((), out, err) = loop {
            match next(&hear)? {
                Some(said) => break said,
                None => full()?,
            }
        };
        if !program.did_well() {
            return Ok(Err(No::Nowhere(err)));
        }
        let wanted = out.lines().map(|l| Ok(fs::canonicalize(w.root.join(l))?.to_string_lossy().into_owned())).collect::<Fallible<Vec<_>>>()?;
        Ok(Ok(Plan::of(self, wanted)?))
    }
}
/// what is said within half a second
fn next<T>(hear: &Receiver<T>) -> Fallible<Option<T>> {
    match hear.recv_timeout(Duration::from_millis(500)) {
        Ok(said) => Ok(Some(said)),
        Err(RecvTimeoutError::Timeout) => Ok(None),
        Err(e) => Err(e.into()),
    }
}

/// One thing to be built
struct Step {
    drv: String,
    users: Vec<String>, // who waits for it
    chain: f64,         // seconds, from its start until the last of those could be done
}
struct Blocked {
    step: Step,
    by: usize, // so many others
}
struct Ready(Step);
struct Running {
    step: Step,
    began: Instant,
    program: Program,
}
pub struct Failed {
    pub drv: String,
    pub log: String,
}
impl Failed {
    /// what it is called, with its version
    pub fn title(&self) -> &str {
        self.drv.get("/nix/store/".len() + 33..).unwrap_or(&self.drv).trim_end_matches(".drv")
    }
}
impl Running {
    fn left(&self) -> f64 {
        self.step.chain - self.began.elapsed().as_secs_f64()
    }
}

struct Plan<'t> {
    turn: &'t Turn<'t>,
    wanted: Vec<String>,
    times: Times,
    blocked: HashMap<String, Blocked>,
    ready: Vec<Ready>, // the longest chain is last
}

impl<'t> Plan<'t> {
    fn of(turn: &'t Turn, wanted: Vec<String>) -> Fallible<Plan<'t>> {
        let w = turn.world;
        let times = Times::read(w);
        let said = w.ask(&[&["nix-store", "-r", "--dry-run"].map(String::from)[..], &wanted].concat())?.err;
        let todo: BTreeSet<&str> = said
            .split("will be fetched")
            .next()
            .unwrap_or_default()
            .lines()
            .map(str::trim)
            .filter(|l| l.starts_with("/nix/store/") && l.ends_with(".drv"))
            .collect();

        let mut needs: BTreeMap<&str, BTreeSet<&str>> = BTreeMap::new();
        let mut users: BTreeMap<&str, Vec<&str>> = BTreeMap::new();
        for &drv in &todo {
            // what it is made from stands in it, each in quotes
            let text = fs::read_to_string(drv)?;
            let from: BTreeSet<&str> = text.split('"').filter_map(|word| todo.get(word).copied()).collect();
            from.iter().for_each(|on| users.entry(on).or_default().push(drv));
            needs.insert(drv, from);
        }
        let mut chains = HashMap::new();
        for drv in &todo {
            measure(drv, &users, &times, &mut chains);
        }

        let mut plan = Plan { turn, wanted, times, blocked: HashMap::new(), ready: Vec::new() };
        for (drv, from) in needs {
            let users = users.remove(drv).unwrap_or_default().into_iter().map(String::from).collect();
            let step = Step { drv: drv.to_owned(), users, chain: chains[drv] };
            match from.len() {
                0 => plan.free(step),
                by => _ = plan.blocked.insert(drv.to_owned(), Blocked { step, by }),
            }
        }
        Ok(plan)
    }
    fn free(&mut self, step: Step) {
        let at = self.ready.partition_point(|r| r.0.chain < step.chain);
        self.ready.insert(at, Ready(step));
    }

    fn build(mut self) -> Fallible<Result<Vec<String>, No>> {
        let (told, hear) = channel();
        let mut running: HashMap<String, Running> = HashMap::new();
        let mut failed = Vec::new();
        loop {
            while running.len() < 16 && (running.is_empty() || room() >= 9.0) {
                let Some(ready) = self.ready.pop() else { break };
                let one = self.start(ready, &running, told.clone())?;
                running.insert(one.step.drv.clone(), one);
            }
            if running.is_empty() {
                break; // all is done, or waits for what failed
            }
            let Some((drv, _, log)) = next(&hear)? else {
                full()?; // and with us goes all that runs
                continue;
            };
            let Some(Running { step, began, program }) = running.remove(&drv) else { continue };
            if program.did_well() {
                self.times.took(&step.drv, began.elapsed().as_secs_f64());
                self.done(step);
            } else {
                failed.push(Failed { drv, log });
            }
        }
        let w = self.turn.world;
        self.times.write(w)?;
        if !failed.is_empty() {
            failed.sort_by(|a, b| name(&a.drv).cmp(name(&b.drv)));
            return Ok(Err(No::Failed { steps: failed, waiting: self.blocked.len() }));
        }
        let all = w.sure(&[&["nix-store", "-r"].map(String::from)[..], &self.wanted].concat())?;
        Ok(Ok(all.lines().map(String::from).collect()))
    }
    fn start(&self, Ready(step): Ready, running: &HashMap<String, Running>, told: Sender<(String, String, String)>) -> Fallible<Running> {
        let w = self.turn.world;
        // nothing that is left, or runs, has a chain that is much longer
        let blocked = self.blocked.values().map(|b| b.step.chain);
        let longest = running.values().map(Running::left).chain(blocked).fold(step.chain, f64::max);
        let cores = if step.chain > 0.85 * longest { w.cores } else { w.cores / 4 };
        let command = w.command(&["nix-store", "-r", &step.drv, "-j", "1", "--cores", &cores.to_string()]);
        let program = Program::start(command, step.drv.clone(), told)?;
        Ok(Running { step, began: Instant::now(), program })
    }
    fn done(&mut self, step: Step) {
        for user in step.users {
            let Some(mut b) = self.blocked.remove(&user) else { continue };
            b.by -= 1;
            match b.by {
                0 => self.free(b.step),
                _ => _ = self.blocked.insert(user, b),
            }
        }
    }
}
fn measure<'a>(drv: &'a str, users: &BTreeMap<&str, Vec<&'a str>>, times: &Times, chains: &mut HashMap<&'a str, f64>) -> f64 {
    if let Some(&known) = chains.get(drv) {
        return known;
    }
    let behind = users.get(drv).into_iter().flatten().map(|user| measure(user, users, times, chains)).fold(0.0, f64::max);
    let chain = behind + times.0.get(name(drv)).copied().unwrap_or(5.0);
    chains.insert(drv, chain);
    chain
}

/// How long each took at best, whichever version: what it took last time holds for the next one
struct Times(BTreeMap<String, f64>);
impl Times {
    fn read(w: &World) -> Times {
        let text = fs::read_to_string(w.cache.join("times")).unwrap_or_default();
        Times(text.lines().filter_map(|l| l.split_once(' ')).filter_map(|(name, took)| Some((name.to_owned(), took.parse().ok()?))).collect())
    }
    fn took(&mut self, drv: &str, seconds: f64) {
        let best = self.0.entry(name(drv).to_owned()).or_insert(f64::INFINITY);
        *best = best.min((seconds * 10.0).round() / 10.0);
    }
    fn write(&self, w: &World) -> std::io::Result<()> {
        write_whole(&w.cache.join("times"), &self.0.iter().map(|(name, took)| format!("{name} {took}\n")).collect::<String>())
    }
}
/// without where it is, its hash and its version
pub fn name(drv: &str) -> &str {
    let full = drv.get("/nix/store/".len() + 33..).unwrap_or(drv).trim_end_matches(".drv");
    let version = full.as_bytes().windows(2).position(|two| two[0] == b'-' && two[1].is_ascii_digit());
    &full[..version.unwrap_or(full.len())]
}

/// What of a log says why it failed: the first lines that complain, or else the last
pub fn excerpt(log: &str) -> Vec<&str> {
    const LOUD: [&str; 14] = [
        "rror:",
        "rror[",
        "panicked",
        "ERROR",
        "not found",
        "No such",
        "undefined ",
        "outside of",
        "cannot",
        "requires",
        "Unknown option",
        "fatal",
        "Could NOT",
        "ended with",
    ];
    const QUIET: [&str; 12] =
        ["warning", "checking", "-- ", "note:", "setlocale", "preserve owner", "Werror", "libtool", "strerror", "make[", "Cannot build", "build of"];
    let says = |line: &str, any: &[&str]| any.iter().any(|word| line.contains(word));
    let lines: Vec<&str> = log.lines().filter(|l| !l.is_empty() && !l.trim_start().starts_with("> ")).collect();
    if let Some(at) = lines.iter().position(|l| l.starts_with("FAILED") || l.starts_with("NO ") || l.contains("Traceback")) {
        return lines[at..].iter().take(6).copied().collect();
    }
    let loud: Vec<&str> = lines.iter().filter(|l| says(l, &LOUD) && !says(l, &QUIET)).take(3).copied().collect();
    if loud.is_empty() { lines[lines.len().saturating_sub(5)..].to_vec() } else { loud }
}
