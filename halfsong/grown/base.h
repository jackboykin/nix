// What as and ld share: text, lists, tables, files, and how an object file is laid out.
// Memory is taken and never given back: both run once and stop.
#pragma once
#include <libc.h>

using u8 = uint8_t;
using u16 = uint16_t;
using u32 = uint32_t;
using u64 = uint64_t;
using i64 = int64_t;

inline const char *running_as = "?";

[[noreturn]] inline void fail(const char *how, ...) {
  va_list l;
  va_start(l, how);
  fprintf(stderr, "%s: ", running_as);
  vfprintf(stderr, how, l);
  fputc('\n', stderr);
  exit(1);
}

inline void sure(long r, const char *what) { if (r < 0) fail("%s: error %ld", what, -r); }      // what the kernel said

inline char *pool, *pool_end;
inline void *take(u64 size) {
  size = (size + 15) & -16ul;
  if (size > u64(pool_end - pool)) {
    u64 n = size > 1 << 24 ? size : 1 << 24;
    pool = (char *)calloc(1, n);
    if (!pool) fail("out of memory");
    pool_end = pool + n;
  }
  void *p = pool;
  pool += size;
  return p;
}
template <class T> T *make(u64 n = 1) { return (T *)take(n * sizeof(T)); }

struct Text {
  const char *at;
  u32 size;
  constexpr Text() : at(""), size(0) {}
  constexpr Text(const char *s) : at(s), size(__builtin_strlen(s)) {}
  constexpr Text(const char *s, u64 n) : at(s), size(n) {}
  bool operator==(Text o) const { return size == o.size && !memcmp(at, o.at, size); }
  char operator[](u32 i) const { return i < size ? at[i] : 0; }
  Text from(u32 n) const { return n < size ? Text(at + n, size - n) : Text(); }
  Text upto(u32 n) const { return {at, n < size ? n : size}; }
  bool starts(Text o) const { return size >= o.size && !memcmp(at, o.at, o.size); }
  bool ends(Text o) const { return size >= o.size && !memcmp(at + size - o.size, o.at, o.size); }
  u32 find(char c) const {      // its size, if it is not there
    u32 i = 0;
    while (i < size && at[i] != c) i++;
    return i;
  }
  // of a path: the last name in it, and the directory that has it
  Text last() const { u32 i = size; while (i && at[i - 1] != '/') i--; return from(i); }
  Text above() const { u32 n = last().size; return upto(size > n ? size - n - 1 : 0); }
  u32 hash() const {
    u32 h = 5381;               // as DT_GNU_HASH has it
    for (u32 i = 0; i < size; i++) h = h * 33 + u8(at[i]);
    return h;
  }
};

inline Text join(Text a, Text b, Text c = {}) {
  char *s = make<char>(a.size + b.size + c.size + 1);
  memcpy(s, a.at, a.size);
  memcpy(s + a.size, b.at, b.size);
  memcpy(s + a.size + b.size, c.at, c.size);
  return {s, u64(a.size) + b.size + c.size};
}

template <class T> struct List {
  T *at = nullptr;
  u32 count = 0, room = 0;
  T &add(T v = {}) {
    if (count == room) grow(count + 1);
    return at[count++] = v;
  }
  void grow(u32 n) {
    if (n <= room) return;
    u32 r = room ? room : 8;
    while (r < n) r *= 2;
    T *to = make<T>(r);
    if (count) memcpy((void *)to, (void *)at, count * sizeof(T));
    at = to;
    room = r;
  }
  T &operator[](u32 i) const { return at[i]; }
  T *begin() const { return at; }
  T *end() const { return at + count; }
  T &last() const { return at[count - 1]; }
};

// Things that have a name, in the order they came
template <class T> struct Table {
  T **slot = nullptr;
  u32 mask = 0;
  List<T *> all;
  T *find(Text name) const {
    if (!mask) return nullptr;
    for (u32 i = name.hash() * 0x9E3779B1u >> 7;; i++)
      if (T *t = slot[i & mask]; !t || t->name == name) return t;
  }
  T &operator[](Text name) {    // made, if it is new
    if (T *t = find(name)) return *t;
    T *t = make<T>();
    t->name = name;
    all.add(t);
    if (all.count * 2 > mask) {
      mask = mask ? mask * 2 + 1 : 255;
      slot = make<T *>(mask + 1);
      for (T *o : all) put(o);
    } else put(t);
    return *t;
  }
private:
  void put(T *t) {
    u32 i = t->name.hash() * 0x9E3779B1u >> 7;
    while (slot[i & mask]) i++;
    slot[i & mask] = t;
  }
};

struct Bytes : List<u8> {
  void put(u64 v, u32 n) { for (grow(count + n); n--; v >>= 8) at[count++] = v; }
  void copy(const void *p, u64 n) {
    grow(count + n);
    if (n) memcpy(at + count, p, n);
    count += n;
  }
  void fill(u32 n) { grow(count + n); memset(at + count, 0, n); count += n; }
  void align(u32 n) { fill(-count & (n - 1)); }
  template <class T> void put(const T &v) { copy(&v, sizeof v); }
  u32 text(Text t) { u32 p = count; copy(t.at, t.size); put(0, 1); return p; }
};

inline void set(u8 *p, u64 v, u32 n) { for (; n--; v >>= 8) *p++ = v; }
inline u64 get(const u8 *p, u32 n) { u64 v = 0; while (n--) v = v << 8 | p[n]; return v; }
inline u32 uleb(u8 *p, u64 v) {
  u32 n = 0;
  do { p[n] = (v & 127) | (v > 127 ? 128 : 0); v >>= 7; n++; } while (v);
  return n;
}
inline u32 sleb(u8 *p, i64 v) {
  for (u32 n = 0;; n++) {
    u8 b = v & 127;
    v >>= 7;
    if ((v == 0 && !(b & 64)) || (v == -1 && b & 64)) { p[n] = b; return n + 1; }
    p[n] = b | 128;
  }
}

inline Text read_file(const char *name) {       // a zero follows it
  int f = open(name, O_RDONLY);
  if (f < 0) fail("%s: cannot be read", name);
  u64 size = lseek(f, 0, SEEK_END), n = 0;
  lseek(f, 0, SEEK_SET);
  char *s = make<char>(size + 1);
  while (n < size) {
    i64 r = read(f, s + n, size - n);
    if (r <= 0) fail("%s: cannot be read", name);
    n += r;
  }
  close(f);
  return {s, size};
}

inline void write_file(const char *name, const u8 *p, u64 size, int mode) {
  int f = open(name, O_WRONLY | O_CREAT | O_TRUNC, mode);
  if (f < 0) fail("%s: cannot be written", name);
  while (size) {
    i64 r = write(f, p, size);
    if (r <= 0) fail("%s: cannot be written", name);
    p += r;
    size -= r;
  }
  close(f);
}

// ---- ELF

struct FileHeader {
  u8 magic[16];
  u16 type, machine;
  u32 version;
  u64 entry, segments, sections;
  u32 flags;
  u16 size, segment_size, segment_count, section_size, section_count, names;
};
struct Segment { u32 type, flags; u64 at, address, physical, size, memory, align; };
struct Header { u32 name, type; u64 flags, address, at, size; u32 link, info; u64 align, each; };
struct Sym { u32 name; u8 info, other; u16 section; u64 value, size; };
struct Rela { u64 at; u32 type, symbol; i64 add; };

enum { NOTHING, PROGBITS, SYMTAB, STRTAB, RELA, HASH, DYNAMIC, NOTE, NOBITS, DYNSYM = 11, INIT_ARRAY = 14, FINI_ARRAY, PREINIT_ARRAY, GROUP,
  GNU_HASH = 0x6FFFFFF6, VERDEF = 0x6FFFFFFD, VERNEED, VERSYM };
enum { WRITE = 1, ALLOC = 2, EXEC = 4, MERGE = 0x10, STRINGS = 0x20, INFO_LINK = 0x40, IN_GROUP = 0x200, TLS = 0x400, RETAIN = 0x200000, EXCLUDE = 0x80000000 };
enum { LOCAL, GLOBAL, WEAK, UNIQUE = 10 };
enum { NOTYPE, OBJECT, FUNC, SECTION, FILE_NAME, COMMON, THREAD, IFUNC = 10 };
enum { DEFAULT, INTERNAL, HIDDEN, PROTECTED };
enum : u16 { UNDEFINED = 0, ABSOLUTE = 0xFFF1, IN_COMMON = 0xFFF2 };

enum {
  R_NONE, R_64, R_PC32, R_GOT32, R_PLT32, R_COPY, R_GLOB_DAT, R_JUMP_SLOT, R_RELATIVE, R_GOTPCREL, R_32, R_32S, R_16, R_PC16, R_8, R_PC8,
  R_DTPMOD64, R_DTPOFF64, R_TPOFF64, R_TLSGD, R_TLSLD, R_DTPOFF32, R_GOTTPOFF, R_TPOFF32, R_PC64, R_GOTOFF64, R_GOTPC32,
  R_SIZE32 = 32, R_SIZE64, R_GOTPC32_TLSDESC, R_TLSDESC_CALL, R_TLSDESC, R_IRELATIVE, R_GOTPCRELX = 41, R_REX_GOTPCRELX
};
