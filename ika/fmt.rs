//! Puts the Nix of both machines in order, or only says what is not. What the rules are is in dev/rules.nix

use std::{env, fs};

use crate::world::{Fallible, World};

/// written in a way of their own
const APART: [&str; 6] = ["halfsong", "apple", "packages", "ika", "test", "dev"];

/// An error, if something is left to be said of it
pub fn fmt(w: &World, fix: bool) -> Fallible<()> {
    // Helix has every grammar built, beside itself
    let path = env::var_os("PATH").unwrap_or_default();
    let hx = env::split_paths(&path).map(|dir| w.root.join(dir).join("hx")).find(|hx| hx.exists()).ok_or("hx is not there, and it has the grammars")?;
    let grammars = fs::canonicalize(hx)?.with_file_name("runtime").join("grammars");
    let lib = if grammars.join("nu.so").exists() { "so" } else { env::consts::DLL_EXTENSION };
    let rules = w.think("ika/fmt.nix", "files", &[("grammars", &grammars.to_string_lossy()), ("lib", lib)])?;
    let rule = |name: &str| rules.join("said").join(name).to_string_lossy().into_owned();

    let config = ["--custom-languages", "allow", "--config", &rule("sgconfig.yml")];
    let said = w.ask(&[&["ast-grep", "test", "--skip-snapshot-tests"], &config[..]].concat())?;
    if !said.well {
        return Err((said.out + &said.err).into());
    }
    let run = |argv: &[&str], apart: Option<(&str, &str)>| -> Fallible<bool> {
        let apart = apart.iter().flat_map(|(flag, not)| APART.map(|name| [(*flag).to_owned(), format!("{not}{name}")])).flatten();
        Ok(w.command(argv).args(apart).arg(".").status().map_err(|e| format!("{}: {e}", argv[0]))?.success())
    };
    let (exclude, globs) = (Some(("--exclude", "./")), Some(("--globs", "!")));
    if fix {
        run(&["alejandra", "--quiet"], exclude)?;
        run(&["ast-grep", "scan", "--rule", &rule("fixes.yml"), "--update-all"], globs)?;
    }
    // each of them has its say, whatever the one before it found
    let (check, fix): (&[&str], &[&str]) = if fix { (&[], &["--fix"]) } else { (&["--check"], &[]) };
    let all = [
        run(&[&["alejandra", "--quiet"], check].concat(), exclude)?,
        run(&[&["ast-grep", "scan"], &config[..]].concat(), globs)?,
        run(&[&["nib", "check", "--ignore", "shadowed-binding"], fix].concat(), None)?,
    ];
    if all == [true; 3] { Ok(()) } else { Err("it is not in order".into()) }
}
