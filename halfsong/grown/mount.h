// What our C library does not have: mounts, and who sees them
#pragma once
#include "base.h"

inline long call(long n, long a = 0, long b = 0, long c = 0, long d = 0, long e = 0) {
  long r;
  register long r10 asm("r10") = d, r8 asm("r8") = e;
  asm volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c), "r"(r10), "r"(r8) : "rcx", "r11", "memory");
  return r;
}
enum { GETUID = 102, GETGID = 104, GETEUID = 107, GETPPID = 110, SETRESUID = 117, SETRESGID = 119, PIVOT_ROOT = 155, SETRLIMIT = 160, CHROOT, MOUNT = 165, UMOUNT, UNSHARE = 272, SETNS = 308,
  FINIT_MODULE = 313, MOVE_MOUNT = 429, FSOPEN, FSCONFIG, FSMOUNT };
enum { READ_ONLY = 1, NO_SETUID = 2, NO_DEVICES = 4, REMOUNT = 32, BIND = 4096, MOVE = 8192, RECURSIVE = 16384, PRIVATE = 1 << 18, SLAVE = 1 << 19 };
enum { NEW_MOUNTS = 0x20000, NEW_USER = 0x10000000, HERE = -100 };

// a new mount of what says how, that is nowhere yet
struct Mounting {
  const char *what;
  long fs;
  Mounting(const char *type) : what(type), fs(call(FSOPEN, (long)type, 0)) {}
  void set(const char *key, const char *value) { step(call(FSCONFIG, fs, 1, (long)key, (long)value, 0)); }
  void set(const char *key, long file) { step(call(FSCONFIG, fs, 5, (long)key, 0, file)); }
  long made(long flags) {
    step(call(FSCONFIG, fs, 6));
    step(call(FSMOUNT, fs, 0, flags));
    return last;
  }
  long last = 0;                // or the first error
  void step(long r) { if (last >= 0) last = fs < 0 ? fs : r; }
};

inline long put_at(long mount, const char *at) { return call(MOVE_MOUNT, mount, (long)"", HERE, (long)at, 4); }
