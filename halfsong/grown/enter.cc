// enter NAME CMD ARGS...: starts CMD in the view NAME: /usr is /views/NAME, and /etc its etc if
// it has one, for it and all it starts, and stays that. CMD is told it is called what this was, if that is not enter.
// /views/NAME/door/PROGRAM is this too: PROGRAM starts in the view whose door it is, if
// whoever asks is a launcher. That is a program that has put a door in its own PATH, and by
// that begins a request with each thing it starts. One that was only handed such a PATH is
// part of a request itself, and so is what it starts: that stays in the view they are in.
// /views/current is the newest, and has the door for a launcher that does not choose.
// It is setuid, as only root may say what /usr is; one can only choose among the views root
// has put there, and CMD runs as whoever asked. Where it has no such power, CMD still starts,
// in the view that is there: older perhaps, never a mix.
#include "view.h"

static char had[1 << 22], text[4096];           // no memory is taken: that would be most of the time spent

static bool is_door(Text dir) { return dir.starts("/views/") && dir.ends("/door") && dir.size > 12; }
static bool has_door(Text path) {
  while (path.size) { u32 n = path.find(':'); if (is_door(path.upto(n))) return true; path = path.from(n + 1); }
  return false;
}
static bool is_launcher(long pid) {             // what it was started with does not have a door
  snprintf(text, sizeof text, "/proc/%ld/environ", pid);
  int f = open(text, O_RDONLY);
  if (f < 0) return false;
  u64 n = 0;
  for (i64 r; (r = read(f, had + n, sizeof had - 1 - n)) > 0;) n += r;
  close(f);
  for (Text all = {had, n}; all.size;) {
    Text one = all.upto(all.find(0));
    if (one.starts("PATH=")) return !has_door(one.from(5));
    all = all.from(one.size + 1);
  }
  return true;
}
static void forget_door(char **all) {
  for (; *all; all++) {
    Text one = *all;
    if (!one.starts("PATH=")) continue;
    char *start = *all + 5, *p = start;
    for (Text path = one.from(5); path.size;) {
      Text dir = path.upto(path.find(':'));
      path = path.from(dir.size + 1);
      if (is_door(dir)) continue;
      if (p > start) *p++ = ':';
      memmove(p, dir.at, dir.size); p += dir.size;
    }
    *p = 0;
  }
}

static bool is_name(Text name) { return name.size && name[0] != '.' && name.find('/') == name.size && name.size < 256; }
static void go(const char *name) {
  snprintf(text, sizeof text, "/views/%s", name);
  if (access(text, 0)) fail("%s: there is no such view", name);
  alone();
  auto put = [&](const char *at) {
    while (call(UMOUNT, (long)at, 2) >= 0) {}                           // of the view we were in
    if (!access(text, 0)) bind(text, at);
  };
  put("/usr");
  snprintf(text, sizeof text, "/views/%s/etc", name);
  put("/etc");
}
static void be_oneself(char **env) {
  long g = call(GETGID), u = call(GETUID);
  if (call(SETRESGID, g, g, g) < 0 || call(SETRESUID, u, u, u) < 0) fail("cannot be whoever asked");
  forget_door(env);
}

[[noreturn]] static void cannot(const char *what) {
  int why = errno;
  fprintf(stderr, "enter: %s: %s\n", what, why == 2 ? "is not there" : "cannot be run");
  exit(why == 2 ? 127 : 126);
}

int main(int argc, char **argv, char **env) {
  running_as = "enter";
  Text path = started_by(env), program = path.last();
  Text door = path.upto(path.size - program.size - 1);
  bool power = call(GETEUID) == 0;

  if (!is_door(door)) {
    if (argc < 3) fail("enter NAME CMD ARGS...");
    if (!is_name(argv[1])) fail("%s: not the name of a view", argv[1]);
    if (power) go(argv[1]);
    be_oneself(env);
    const char *cmd = argv[2];
    if (Text called = argv[0]; !(called == "enter") && !called.ends("/enter")) argv[2] = argv[0];
    execvp(cmd, argv + 2);
    if (errno == 8) {           // a script that does not say for whom
      argv[1] = (char *)"sh"; argv[2] = (char *)cmd;
      execve("/usr/bin/sh", argv + 1, env);
    }
    cannot(cmd);
  }
  if (power && is_launcher(call(GETPPID))) {
    static char name[256] = "current";
    if (Text n = door.from(7).upto(door.size - 12); is_name(n)) { memcpy(name, n.at, n.size); name[n.size] = 0; }
    go(name);
  }
  be_oneself(env);
  snprintf(text, sizeof text, "/usr/bin/%s", program.at);
  execve(text, argv, env);
  cannot(text);
}
