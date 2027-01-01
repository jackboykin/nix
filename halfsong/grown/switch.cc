// switch IMAGE: the view that IMAGE holds is the newest from now on. What runs stays where
// it is; what is asked for next starts there. The view goes by the image's name
#include "view.h"
#include <dirent.h>

enum { SETGROUPS = 116 };
template <class... Words> static void run(long user, Words... words) {
  const char *argv[] = {words..., nullptr};
  int child = fork(), status;
  if (!child) {
    if (user && (call(SETGROUPS, 0, 0) < 0 || call(SETRESUID, user, user, user) < 0)) exit(1);
    execv(argv[0], (char **)argv);
    exit(127);
  }
  waitpid(child, &status, 0);
}

int main(int argc, char **argv) {
  running_as = "switch";
  if (argc != 2) fail("switch IMAGE");
  Text name = Text(argv[1]).last();
  int all = open("/proc/1/ns/mnt", O_RDONLY);   // where all can see it, not just we
  sure(all, "/proc/1/ns/mnt");
  sure(call(SETNS, all, NEW_MOUNTS), "where the first program is");
  const char *at = join("/views/", name).at;
  if (access(at, 0)) {
    sure(mkdir(at, 0755) ? -1 : 0, at);
    lay_out(argv[1], "/nix/store", at);
  }
  unlink("/views/.current");
  if (symlink(name.at, "/views/.current") || rename("/views/.current", "/views/current")) fail("/views/current: cannot be changed");
  unlink("/views/next");
  // those who start things for others look again at what there is to start
  run(0, "/usr/bin/systemctl", "daemon-reload");
  run(0, "/usr/bin/systemctl", "reload", "dbus-broker", "user@*");
  // a user's bus only listens to them
  DIR *d = opendir("/run/user");
  while (dirent *e = d ? readdir(d) : nullptr) {
    long user = atol(e->d_name);
    Text bus = join("/run/user/", e->d_name, "/bus");
    if (user && !access(bus.at, 0)) run(user, "/usr/bin/busctl", "-q", join("--address=unix:path=", bus).at, "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ReloadConfig");
  }
  return 0;
}
