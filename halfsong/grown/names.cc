// names OUT PACKAGE... [-under PACKAGE...]: the names of all PACKAGEs as one tree, in an image
// the kernel mounts (EROFS). A file there is only a name: it says which file of the store has
// what is in it. A link into the store is just another way to say which one. Packages may give
// the same name if they mean the same by it; else there is no such view. Where those
// after -under give a name that one before them has, that one is meant.
// door/ has a way in for each program: see enter.cc
#include "tree.h"

enum { BLOCK = 4096, SLOT = 32 };
enum { PLAIN = 0, INLINE = 2, CHUNKS = 4 };     // where the data of an inode is

// ---- the image

struct Entry { Text name; Node *node; };

static void entries(Node &n, bool numbers) {    // in blocks, each with its own names at its end
  static List<Entry> all;
  all.count = 0;
  all.add({".", &n}); all.add({"..", n.up});
  for (Node *i : n.in) all.add({i->last(), i});
  qsort(all.at, all.count, sizeof(Entry), by_name);
  n.data.count = 0;
  for (u32 i = 0; i < all.count;) {
    n.data.align(BLOCK);
    u32 to = i, size = 0;
    while (to < all.count && size + 12 + all[to].name.size <= BLOCK) size += 12 + all[to++].name.size;
    u32 name = (to - i) * 12;
    for (u32 k = i; k < to; k++) {
      Node *m = all[k].node;
      n.data.put(numbers ? m->at / SLOT : 0, 8);
      n.data.put(name, 2);
      n.data.put(m->is(S_IFDIR) ? 2 : m->is(S_IFLNK) ? 7 : 1, 2);
      name += all[k].name.size;
    }
    for (; i < to; i++) n.data.copy(all[i].name.at, all[i].name.size);
  }
}

static void attribute(Bytes &b, Text name, Text value) {        // trusted.NAME
  b.put(name.size, 1); b.put(4, 1); b.put(value.size, 2);
  b.copy(name.at, name.size); b.copy(value.at, value.size);
  b.align(4);
}
static Bytes attributes(const Node &n) {
  Bytes b;
  if (!n.is(S_IFREG) || !n.size) return b;
  b.fill(12);
  attribute(b, "overlay.metacopy", "");
  attribute(b, "overlay.redirect", n.from);
  return b;
}

int main(int argc, char **argv) {
  running_as = "names";
  if (argc < 3) fail("names OUT PACKAGE...");
  Text first = argv[2];
  u32 slash = first.size;
  while (slash && first.at[slash - 1] != '/') slash--;
  store = join(first.upto(slash ? slash - 1 : 0), "");
  for (int i = 2; i < argc; i++) {
    if (Text(argv[i]) == "-under") { under = true; continue; }
    if (!Text(argv[i]).starts(store)) fail("%s: not in %s", argv[i], store.at);
    walk(argv[i], "");
  }
  under = false;
  if (disagree) fail("%u names have two meanings", disagree);
  if (Node *bin = nodes.find("bin")) {
    add("door", S_IFDIR | 0555, 0, {}, {});
    for (Node *p : bin->in) add(join("door/", p->last()), S_IFLNK | 0777, 0, "/views/enter", {});
  }

  // the root comes first, as its number has 16 bits. What is left over of a directory's
  // blocks, and what a link says, go behind the inode, and may not cross into another block
  u64 at = 2048;                // behind the superblock
  u32 number = 0;
  for (Node *n : nodes.all) {
    n->number = ++number;
    if (n->is(S_IFLNK)) n->data.copy(n->link.at, n->link.size);
    if (n->is(S_IFDIR)) entries(*n, false);
    if (!n->is(S_IFREG)) { n->size = n->data.count; n->blocks = n->size / BLOCK; n->tail = n->size % BLOCK; }
    if (SLOT + n->tail > BLOCK) { n->blocks++; n->tail = 0; }
    u32 head = SLOT + attributes(*n).count;
    at = (at + SLOT - 1) & -u64(SLOT);
    if (n->tail && at % BLOCK + head + n->tail > BLOCK) at = (at + BLOCK - 1) & -u64(BLOCK);
    n->at = at;
    at += head + (n->is(S_IFREG) ? (n->size ? 4 : 0) : n->tail);
  }
  u32 block = (at + BLOCK - 1) / BLOCK;
  for (Node *n : nodes.all) { n->start = n->blocks ? block : 0; block += n->blocks; }

  u64 size = u64(block) * BLOCK;
  u8 *image = make<u8>(size);
  u8 *s = image + 1024;
  set(s, 0xE0F5E1E2, 4);
  set(s + 12, 12, 1);                           // blocks of 1 << 12
  set(s + 14, nodes.all[0]->at / SLOT, 2);
  set(s + 16, nodes.all.count, 8);
  set(s + 24, 1, 8);                            // the time all files have, as in the store
  set(s + 36, block, 4);
  set(s + 80, 4, 4);                            // there are chunks
  for (Node *n : nodes.all) {
    if (n->is(S_IFDIR)) entries(*n, true);
    Bytes a = attributes(*n);
    u8 *p = image + n->at;
    bool file = n->is(S_IFREG);
    set(p, (file ? n->size ? CHUNKS : PLAIN : n->tail ? INLINE : PLAIN) << 1, 2);
    set(p + 2, a.count ? (a.count - 12) / 4 + 1 : 0, 2);
    set(p + 4, n->mode, 2);
    set(p + 6, n->is(S_IFDIR) ? n->dirs + 2 : 1, 2);
    set(p + 8, n->size, 4);
    set(p + 16, file && n->size ? 31 : n->start, 4);    // one chunk for all of it
    set(p + 20, n->number, 4);
    p += SLOT;
    if (a.count) memcpy(p, a.at, a.count);
    p += a.count;
    if (file) { if (n->size) set(p, 0xFFFFFFFF, 4); continue; }         // which is not here
    if (n->size) {
      memcpy(image + u64(n->start) * BLOCK, n->data.at, n->size - n->tail);
      memcpy(p, n->data.at + n->size - n->tail, n->tail);
    }
  }
  write_file(argv[1], image, size, 0444);
  printf("%u names, %lu KB\n", nodes.all.count, size >> 10);
}
