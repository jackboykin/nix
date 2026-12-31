// unpack OUT FILE NAME...: from a .tar.zst, those that are or are in NAME, without the
// directory that all is in
#include "base.h"
#include <zstd.h>

static int in;
static ZSTD_DCtx *z;
static char *from, *to, *p;
static u64 to_at, to_end;
static ZSTD_inBuffer source;
enum { ROOM = 1 << 20 };

static u64 some(char *p, u64 n) {       // the next n bytes; fewer only at the end
  u64 had = 0;
  while (had < n) {
    if (to_at == to_end) {
      if (source.pos == source.size) {
        i64 r = read(in, from, ROOM);
        if (r < 0) fail("cannot be read");
        if (!r) return had;
        source = {from, u64(r), 0};
      }
      ZSTD_outBuffer o = {to, ROOM, 0};
      u64 r = ZSTD_decompressStream(z, &o, &source);
      if (ZSTD_isError(r)) fail("%s", ZSTD_getErrorName(r));
      to_at = 0;
      to_end = o.pos;
      continue;
    }
    u64 k = to_end - to_at < n - had ? to_end - to_at : n - had;
    if (p) memcpy(p + had, to + to_at, k);
    to_at += k;
    had += k;
  }
  return had;
}
static void all(char *p, u64 n) { if (some(p, n) != n) fail("it ends too early"); }

static u64 number(const char *p, int n) {
  u64 v = 0;
  if (*p & 128) { for (int i = 1; i < n; i++) v = v << 8 | u8(p[i]); return v; }
  for (int i = 0; i < n && p[i]; i++) if (p[i] >= '0' && p[i] <= '7') v = v * 8 + p[i] - '0';
  return v;
}
static Text field(const char *p, u32 n) { return Text(p, n).upto(Text(p, n).find(0)); }
static const char *kept(Text t) { return join(t, "").at; }

int main(int argc, char **argv) {
  running_as = "unpack";
  if (argc < 4) fail("unpack OUT FILE NAME...");
  in = open(argv[2], O_RDONLY);
  if (in < 0) fail("%s: cannot be read", argv[2]);
  z = ZSTD_createDCtx();
  ZSTD_DCtx_setParameter(z, ZSTD_d_windowLogMax, 31);
  from = make<char>(ROOM);
  to = make<char>(ROOM);
  p = make<char>(ROOM);
  mkdir(argv[1], 0755);
  if (chdir(argv[1])) fail("%s: cannot be made", argv[1]);
  Text long_name, long_link;
  bool *found = make<bool>(argc);
  char h[512];
  while (some(h, 512) == 512 && *h) {
    u64 size = number(h + 124, 12), pad = -size & 511;
    char kind = h[156];
    if (kind == 'L' || kind == 'K' || kind == 'x' || kind == 'g') {     // more about the one that follows
      char *p = make<char>(size + 1);
      all(p, size);
      all(nullptr, pad);
      if (kind == 'L') long_name = field(p, size);
      if (kind == 'K') long_link = field(p, size);
      for (u64 i = 0; kind == 'x' && i < size;) {
        u64 n = strtoul(p + i, nullptr, 10);
        if (!n) fail("a record is broken");
        Text r = Text(p + i, n - 1);
        r = r.from(r.find(' ') + 1);
        if (r.starts("path=")) long_name = r.from(5);
        if (r.starts("linkpath=")) long_link = r.from(9);
        i += n;
      }
      continue;
    }
    Text name = long_name.size ? long_name : h[345] && !memcmp(h + 257, "ustar", 6) ? join(field(h + 345, 155), "/", field(h, 100)) : field(h, 100);
    Text link = long_link.size ? long_link : field(h + 157, 100);
    long_name = long_link = {};
    if (name.starts("./")) name = name.from(2);
    Text top = name.upto(name.find('/') + 1);
    name = name.from(top.size);
    while (name.ends("/")) name = name.upto(name.size - 1);
    bool wanted = false;
    for (int i = 3; i < argc; i++) if (Text n = argv[i]; name == n || (name.starts(n) && name[n.size] == '/')) wanted = found[i] = true;
    if (!wanted) { all(nullptr, size + pad); continue; }
    const char *path = kept(name);
    for (char *s = strchr((char *)path, '/'); s; s = strchr(s + 1, '/')) { *s = 0; mkdir(path, 0755); *s = '/'; }
    if (kind == '5') { mkdir(path, 0755); continue; }
    if (kind == '2') { if (symlink(kept(link), path)) fail("%s: cannot be linked", path); continue; }
    if (kind && kind != '0') fail("%s: a kind of file we do not know", path);
    int f = open(path, O_WRONLY | O_CREAT | O_TRUNC, number(h + 100, 8) & 0111 ? 0755 : 0644);
    if (f < 0) fail("%s: cannot be written", path);
    for (u64 left = size; left;) {
      u64 n = left < ROOM ? left : ROOM;
      all(p, n);
      for (u64 at = 0; at < n;) { i64 r = write(f, p + at, n - at); if (r <= 0) fail("%s: cannot be written", path); at += r; }
      left -= n;
    }
    close(f);
    all(nullptr, pad);
  }
  for (int i = 3; i < argc; i++) if (!found[i]) fail("%s: it is not in there", argv[i]);
}
