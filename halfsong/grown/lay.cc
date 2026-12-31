// lay ROOT: in an initrd: makes the system under ROOT one that programs can start in. Its store
// has the image of a view, and that is the newest from now on. Which one, view=NAME on the
// kernel's command line says, or else `next` in ROOT/views, once, or `current`. NAME can be such
// a link as well
#include "view.h"

static Text asked_for() {
  char *words = make<char>(4096);        // the kernel does not say how long it is
  int f = open("/proc/cmdline", O_RDONLY);
  Text view, line = {words, u64(read(f, words, 4095))};
  close(f);
  while (line.size) { Text w = line.upto(line.find(' ')); if (w.starts("view=")) view = w.from(5).upto(w.from(5).find('\n')); line = line.from(w.size + 1); }
  return view;
}
// /etc/machine-id is a link to this, and systemd cannot make it there
static void know_oneself() {
  const char *at = "var/lib/machine-id", *next = "var/lib/.machine-id";
  if (!access(at, 0)) return;
  char uuid[36], id[33];
  int f = open("/proc/sys/kernel/random/uuid", O_RDONLY);
  if (read(f, uuid, sizeof uuid) != sizeof uuid) fail("the kernel gives no uuid");
  close(f);
  u32 n = 0;
  for (char c : uuid) if (c != '-') id[n++] = c;
  id[n++] = '\n';
  mkdir("var", 0755); mkdir("var/lib", 0755);
  write_file(next, (const u8 *)id, n, 0444);
  if (rename(next, at)) fail("%s: cannot be made", at);
}

int main(int argc, char **argv) {
  running_as = "lay";
  if (argc != 2) fail("lay ROOT");
  if (chdir(argv[1])) fail("%s: is not there", argv[1]);
  Text name = asked_for();
  if (!name.size) { rename("views/next", "views/current"); name = "current"; }
  char *to = make<char>(4096);
  if (long n = readlink(join("views/", name).at, to, 4095); n > 0) name = to;
  name = join(name, "");

  const char *at = join("views/", name).at;
  mkdir("views", 0755); mkdir(at, 0755); mkdir("usr", 0755);
  lay_out(join("nix/store/", name).at, "nix/store", at);
  unlink("views/current");
  if (symlink(name.at, "views/current")) fail("views/current: cannot be made");
  // what is outside of any view, the first program, is in this one
  bind(at, "usr");
  if (!access("usr/etc", 0)) {          // else /etc is the root's own
    mkdir("etc", 0755);
    bind("usr/etc", "etc");
    know_oneself();
  }
  // programs have these names in them
  constexpr struct { const char *name, *to; } links[] = {{"lib64", "usr/lib"}, {"lib", "usr/lib"}, {"bin", "usr/bin"}, {"sbin", "usr/bin"}};
  for (auto &l : links) {
    unlink(l.name);
    if (symlink(l.to, l.name)) fail("%s: cannot be made", l.name);
  }
  Text enter = read_file("usr/lib/view/enter");
  unlink("views/enter");
  write_file("views/enter", (const u8 *)enter.at, enter.size, 0755);
  if (chmod("views/enter", 04755)) fail("views/enter: cannot be setuid");
}
