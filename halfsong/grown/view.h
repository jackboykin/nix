// What a view is to the kernel: an image that holds only names, over the store that holds
// the files
#pragma once
#include "mount.h"

inline void sure(long r, const char *what) { if (r < 0) fail("%s: error %ld", what, -r); }
inline void bind(const char *from, const char *to) {
  sure(call(MOUNT, (long)from, (long)to, 0, BIND, 0), to);
  sure(call(MOUNT, 0, (long)to, 0, REMOUNT | BIND | READ_ONLY | NO_SETUID | NO_DEVICES, 0), to);
}
// what is mounted from now on is seen by nobody else, but what others mount still arrives
inline void alone() {
  sure(call(UNSHARE, NEW_MOUNTS), "mounts of its own");
  sure(call(MOUNT, 0, (long)"/", 0, RECURSIVE | SLAVE, 0), "/");
}
inline void lay_out(const char *image, const char *store, const char *at) {
  constexpr long flags = READ_ONLY | NO_SETUID | NO_DEVICES;
  Mounting names("erofs");
  names.set("source", image);
  long n = names.made(flags);
  sure(n, image);
  Mounting view("overlay");
  view.set("lowerdir+", n);
  view.set("datadir+", store);
  n = view.made(flags);
  sure(n, image);
  sure(put_at(n, at), at);
}
inline Text last(Text path) { for (u32 n; (n = path.find('/')) < path.size;) path = path.from(n + 1); return path; }
// the path this program was started by, which the kernel leaves behind its environment
inline Text started_by(char **env) {
  while (*env) env++;
  for (u64 *a = (u64 *)(env + 1); *a; a += 2) if (*a == 31) return (const char *)a[1];
  return {};
}
