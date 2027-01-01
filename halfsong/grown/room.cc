// room [-usr DIR]... CMD ARGS...: runs CMD in a root of its own, where /usr is all those DIRs
// at once and nothing else is, but the store, /build and what the kernel gives. The first
// DIR that has a name gives it. Anyone may: it is for building, inside Nix's sandbox. A program
// that starts itself without end takes a room's share of processes, and not the machine
#include "mount.h"

static void mount(const char *from, const char *to, const char *type, long flags, const char *data = "") { sure(call(MOUNT, (long)from, (long)to, (long)type, flags, (long)data), to); }
static void say(const char *name, Text what) {
  int f = open(name, O_WRONLY | O_CREAT, 0644);
  if (f < 0 || write(f, what.at, what.size) != what.size) fail("%s: cannot be written", name);
  close(f);
}

int main(int argc, char **argv) {
  running_as = "room";
  List<const char *> dirs;
  int i = 1;
  for (; i + 1 < argc && Text(argv[i]) == "-usr"; i += 2) dirs.add(argv[i + 1]);
  if (i >= argc || !dirs.count) fail("room [-usr DIR]... CMD ARGS...");
  long user = call(GETUID), group = call(GETGID);
  sure(call(UNSHARE, NEW_USER | NEW_MOUNTS), "a namespace");
  char map[64];
  say("/proc/self/setgroups", "deny");
  say("/proc/self/uid_map", {map, u64(snprintf(map, sizeof map, "%ld %ld 1", user, user))});
  say("/proc/self/gid_map", {map, u64(snprintf(map, sizeof map, "%ld %ld 1", group, group))});
  mount("none", "/", nullptr, RECURSIVE | PRIVATE);
  mkdir("/build/.room", 0755);
  mount("room", "/build/.room", "tmpfs", 0, "mode=755");
  sure(chdir("/build/.room"), "the room");
  for (const char *d : (const char *[]){"usr", "nix", "nix/store", "proc", "dev", "tmp", "etc", "build", "old"}) mkdir(d, 0755);
  if (dirs.count == 1) mount(dirs[0], "usr", nullptr, BIND | RECURSIVE);
  else {
    Mounting all("overlay");
    for (const char *d : dirs) all.set("lowerdir+", d);
    long m = all.made(0);
    sure(m, "all of /usr");
    sure(put_at(m, "usr"), "/usr");
  }
  for (const char *d : (const char *[]){"nix/store", "proc", "dev"}) mount(join("/", d).at, d, nullptr, BIND | RECURSIVE);
  mkdir("/build/work", 0755);
  mount("/build/work", "build", nullptr, BIND);
  for (const char *l : (const char *[]){"lib64", "lib", "bin", "sbin"}) sure(symlink(Text(l) == "bin" || Text(l) == "sbin" ? "usr/bin" : "usr/lib", l), l);
  say("etc/passwd", {map, u64(snprintf(map, sizeof map, "builder:x:%ld:%ld::/build:/bin/sh\n", user, group))});
  say("etc/group", {map, u64(snprintf(map, sizeof map, "builder:x:%ld:\n", group))});
  sure(call(PIVOT_ROOT, (long)".", (long)"old"), "the new root");
  sure(call(UMOUNT, (long)"/old", 2), "the old root");
  rmdir("/old");
  sure(chdir("/build"), "/build");
  u64 most[] = {1500, 1500};            // the kernel counts them for each namespace of users
  sure(call(SETRLIMIT, 6, (long)most), "the limit on processes");
  execv(argv[i], argv + i);
  fail("%s: cannot be run", argv[i]);
}
