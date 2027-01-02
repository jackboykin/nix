#![forbid(unsafe_code)]
mod build;
mod fmt;
mod hands;
mod look;
mod over;
mod pins;
mod prove;
#[cfg(test)]
mod tests;
mod up;
mod world;

use std::io::{self, Write as _};
use std::process::{Command, ExitCode};
use std::{env, fs};

use build::build;
use fmt::fmt;
use look::Mind;
use over::over;
use prove::{Depth, by_hand, reaches};
use world::{Fallible, HOST, World};

const HELP: &str = "\
ika                 what the makers have that is newer, what closes a hole, and what is left out and why
ika up [NAME...]    takes it, all or only these: checked, built, lived with for a day in a virtual machine, and then
                    one commit for all. What does not go is left out until its makers have another
ika no NAME [WHY]   not this one. If it is taken already, it goes back to the one before
ika add FILE NAME VERSION URL [file|flat]
                    where something new comes from, into that list of packages/sources
ika switch          builds this machine's system and goes over to it; ika boot: at the next start; ika test: until then
ika try PKG...      builds them, and says of each that failed how it ended. =EXPR is what is no package: Nix, where c is all
                    there is here. Of those it says where they are
ika prove [quick|whole|days]
                    whether what is committed here holds, next to master: evaluated and in order; built, and nothing lost,
                    which is what it asks if nothing is said; and lived with, as what ika takes is
ika fmt             puts the Nix of both machines in order; --check only says what is not, and so does git before a commit
Nix decides everything (default.nix). This gets what it wants to know (hands.rs), builds, and commits
";

fn main() -> ExitCode {
    let args: Vec<String> = env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    // git starts its hook by name
    let args = if env::args().next().is_some_and(|us| us.ends_with("pre-commit")) { vec!["fmt", "--check"] } else { args };
    match run(&args) {
        Ok(said) => {
            // who has read enough of it may go
            _ = io::stdout().write_all(said.as_bytes());
            ExitCode::SUCCESS
        }
        Err(e) => {
            eprintln!("{e}");
            ExitCode::FAILURE
        }
    }
}

fn run(args: &[&str]) -> Fallible<String> {
    let w = World::here()?;
    let add = |file, name, version, url, kind| pins::add(&w, file, name, version, url, kind);
    match args {
        [] => return Ok(Mind::new(&w)?.look(&[])?.text("table")),
        ["try", names @ ..] if !names.is_empty() => return attempt(&w, names),
        ["up", names @ ..] => return up::up(&w, names),
        ["no", name] => pins::refuse(&w, name, "not wanted")?,
        ["no", name, why @ ..] => pins::refuse(&w, name, &why.join(" "))?,
        ["add", file, name, version, url] => add(file, name, version, url, "tar")?,
        ["add", file, name, version, url, kind @ ("file" | "flat")] => add(file, name, version, url, kind)?,
        ["prove", "quick"] => return hold(&w, Depth::Quick),
        ["prove"] | ["prove", "whole"] => return hold(&w, Depth::Whole),
        ["prove", "days"] => return hold(&w, Depth::Lived),
        ["fmt"] => fmt(&w, true)?,
        ["fmt", "--check"] => fmt(&w, false)?,
        // for prove.nix, where there is no shell to do it
        ["pass", at, out, program, args @ ..] => pass(at, out, program, args)?,
        [way @ ("switch" | "boot" | "test")] => over(&w, way)?,
        _ => return Err(HELP.into()),
    }
    Ok(String::new())
}

fn attempt(w: &World, names: &[&str]) -> Fallible<String> {
    let all: Vec<String> = names.iter().map(|n| n.strip_prefix('=').map_or_else(|| format!("c.{HOST}.workshop.packages.{n}"), |e| format!("({e})"))).collect();
    let built = build(w, &format!("let c = import ./.; in [ {} ]", all.join(" ")));
    Ok(built.map_err(|no| no.to_string())?.join("\n") + "\n")
}
/// whether what somebody did by hand holds, as what is new has to
fn hold(w: &World, far: Depth) -> Fallible<String> {
    let (was, now) = by_hand(w)?;
    // who is sent away before the end has no verdict, and should not take silence for one
    eprintln!("it is proven only if the last line says so");
    let passed = reaches(w, &was, &now, far).map_err(|stop| stop.no.to_string())?.join(" ");
    if far == Depth::Lived && !passed.contains("day-") {
        return Err(format!("no day was lived, as {HOST} has none. This passed: {passed}").into());
    }
    Ok(format!("it holds: {passed}\n"))
}
/// does this there, and if it went well, `out` is there too
fn pass(at: &str, out: &str, program: &str, args: &[&str]) -> Fallible<()> {
    let status = Command::new(program).args(args).current_dir(at).env("HOME", env::current_dir()?).status()?;
    if status.success() { Ok(fs::write(out, "")?) } else { Err(status.to_string().into()) }
}
