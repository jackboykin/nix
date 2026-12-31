// Packages as one tree of names: each says which file of the store has what is in it, or where
// it points. The same name twice has to mean the same
#pragma once
#include "base.h"
#include <dirent.h>
#include <sys/stat.h>

enum { S_IFLNK = 0120000 };     // our C library had no use for it

struct Node {
  Text name;                    // the whole path in the view, for the table
  u32 mode = 0, size = 0;
  Text link, from;              // of a link; of a file, where in the store
  List<Node *> in;              // of a directory
  Node *up = nullptr;
  u64 at = 0;                   // the inode, in the image
  u32 blocks = 0, tail = 0, start = 0, number = 0, dirs = 0;
  Bytes data;                   // what a directory or a link has in it
  bool chosen = false;          // for an initrd
  bool under = false;           // gives way to what was there before
  Text last() const { u32 i = name.size; while (i && name.at[i - 1] != '/') i--; return name.from(i); }
  bool is(u32 kind) const { return (mode & S_IFMT) == kind; }
};

static Table<Node> nodes;
static Text store;
static u32 disagree;
static bool under;              // from here on they give way

static bool same(Node &n, u32 mode, u64 size, Text link, Text from) {
  if (n.mode != mode) return false;
  if (n.is(S_IFLNK)) return n.link == link;
  return n.is(S_IFDIR) || (n.size == size && (n.from == from || read_file(join(store, n.from).at) == read_file(join(store, from).at)));
}

static Node *add(Text path, u32 mode, u64 size, Text link, Text from) {
  if (Node *n = nodes.find(path)) {
    if (under && !n->under && !((mode & S_IFMT) == S_IFDIR && n->is(S_IFDIR))) return nullptr;
    if (same(*n, mode, size, link, from)) return n;
    fprintf(stderr, "%s: %s means one thing in %s, another in %s\n", running_as, path.at, n->from.at, from.at);
    disagree++;
    return nullptr;
  }
  if (size >> 32) fail("%s: too large", from.at);
  Node &n = nodes[path];
  n.mode = mode; n.size = size; n.link = link; n.from = from; n.under = under;
  if (path.size) {
    u32 i = path.size;
    while (i && path.at[i - 1] != '/') i--;
    n.up = nodes.find(path.upto(i ? i - 1 : 0));
    n.up->in.add(&n);
    if (n.is(S_IFDIR)) n.up->dirs++;
  } else n.up = &n;
  return &n;
}

static int by_name(const void *a, const void *b) {
  Text x = ((const Text *)a)[0], y = ((const Text *)b)[0];
  int r = memcmp(x.at, y.at, x.size < y.size ? x.size : y.size);
  return r ? r : int(x.size) - int(y.size);
}
static void walk(Text at, Text path) {
  struct stat s;
  Text link;
  for (;;) {
    if (lstat(at.at, &s)) fail("%s: is not there", at.at);
    if ((s.st_mode & S_IFMT) != S_IFLNK) break;
    char *to = make<char>(4096);
    link = {to, u64(readlink(at.at, to, 4095))};
    if (!link.starts(store) || link[store.size] != '/') break;
    // the kernel follows no link on the way to a file, so it has to be told where that really is
    const char *real = realpath(at.at, make<char>(4096));
    if (!real) break;
    at = real;
  }
  u32 kind = s.st_mode & S_IFMT;
  // nobody writes to a view, whatever the package says
  u32 mode = kind | (kind == S_IFLNK ? 0777 : kind == S_IFDIR || s.st_mode & 0111 ? 0555 : 0444);
  if (kind != S_IFDIR && kind != S_IFLNK && kind != S_IFREG) fail("%s: neither a file, a directory nor a link", at.at);
  if (!add(path, mode, kind == S_IFREG ? s.st_size : 0, link, at.from(store.size)) || kind != S_IFDIR) return;
  DIR *d = opendir(at.at);
  if (!d) fail("%s: cannot be read", at.at);
  List<Text> in;
  while (dirent *e = readdir(d)) if (Text n = join(e->d_name, ""); !(n == "." || n == "..")) in.add(n);
  closedir(d);
  qsort(in.at, in.count, sizeof(Text), by_name);
  for (Text n : in) walk(join(at, "/", n), path.size ? join(path, "/", n) : n);
}
