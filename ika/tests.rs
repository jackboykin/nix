use crate::build::{excerpt, name};
use crate::hands::date;
use crate::over::added;
use crate::world::unheld;

#[test]
fn names_without_versions() {
    let of = |full: &str| name(&format!("/nix/store/{}-{full}.drv", "0".repeat(32))).to_owned();
    assert_eq!(["git-2.98.0", "qt5compat-6.1", "hand.s", "x-y", "0ad-1"].map(of), ["git", "qt5compat", "hand.s", "x-y", "0ad"]);
}
#[test]
fn why_it_failed() {
    assert_eq!(excerpt("checking for error: no\nx.c:1: error: no\nfine\n"), ["x.c:1: error: no"]);
    assert_eq!(excerpt("a\nb\nc\nd\ne\nf\n"), ["b", "c", "d", "e", "f"]);
    assert_eq!(excerpt(""), [""; 0]);
    assert_eq!(excerpt("error: x\nFAILED: y\nz\n"), ["FAILED: y", "z"]);
}
#[test]
fn days() {
    assert_eq!(date("Thu, 24 Dec 2026 14:03:04 GMT").as_deref(), Some("2026-12-24"));
    assert_eq!(date("Thu, 4 May 2026 14:03:04 GMT").as_deref(), Some("2026-05-04"));
    assert_eq!(date("yesterday"), None);
}
#[test]
fn doors() {
    assert_eq!(added("x runs as root\nudp 1 is open\n", "x runs with y\nudp 1 is open\nudp 11 is open\n"), ["x runs with y", "udp 11 is open"]);
}
#[test]
fn memory() {
    // 32 GB, of which the kernel says that 8 are available. It doesn't count 12 of its caches, and programs hold 10
    let gb = |n: u32| n << 20;
    let says = [("MemTotal", 32), ("MemAvailable", 8), ("SwapTotal", 16), ("SwapFree", 13), ("AnonPages", 4), ("Shmem", 1), ("KernelStack", 1)];
    let text = says.map(|(name, n)| format!("{name}:  {} kB\n", gb(n))).concat() + &format!("PageTables: {} kB\nSecPageTables: 9 kB\n", gb(1));
    assert_eq!(unheld(&text), Some(20.0));
    assert_eq!(unheld("MemTotal: 1 kB\n"), None);
}
