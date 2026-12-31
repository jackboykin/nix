// ld OUT IN...: object files to a program that needs nothing else. All of every file
// goes in: code, then data on pages of its own, as nothing is both written and run, then what
// starts as zeros.

enum { N_SYMBOL = N_MORE };
enum { S_ADDRESS, S_STATE, S_SIZE, S_ALIGN, S_FROM, S_BYTES = 40 };
enum { WANTED, WEAK, ROOM, KNOWN };     // each gives way to those after it

enum { BASE = 0x400000 };

enum { FILES = 5000 };
long files[FILES];              // each: its bytes, name, sections, how many, their addresses
enum { L_BYTES, L_NAME, L_SECTIONS, L_COUNT, L_ADDRESSES, L_SYMBOLS, L_SYMBOL_COUNT, L_NAMES, L_SIZE = 64 };
long file_count;

long little(char *p, long n) {
  long v = 0;
  while (n) { n = n - 1; v = v << 8 | p[n]; }
  return v;
}

long two(char *p) { return p[0] | p[1] << 8; }
long four(char *p) { return p[0] | p[1] << 8 | p[2] << 16 | p[3] << 24; }

long set(char *p, long v, long n) {
  while (n) { p[0] = v & 255; p = p + 1; v = v >> 8; n = n - 1; }
  return 0;
}

long say(char *a, char *b, char *c) {
  complain("ld: "); complain(a); complain(": "); complain(b); complain(" "); complain(c); complain("\n");
  return 0;
}

long symbol(char *name) {
  long *id = named(name);
  if (!id[N_SYMBOL]) id[N_SYMBOL] = alloc(S_BYTES);
  return id[N_SYMBOL];
}

// A section header: name 0, type 4, flags 8, place 24, size 32, link 40, info 44, align 48
long open_object(char *name) {
  long *f = alloc(L_SIZE);
  char *b = read_file(name);
  char *h;
  long i = 0;
  if (!b) { say(name, "no such file", ""); fail(""); }
  if (four(b) != 0x464C457F || two(b + 16) != 1) { say(name, "not an object file", ""); fail(""); }
  f[L_BYTES] = b;
  f[L_NAME] = name;
  f[L_SECTIONS] = b + little(b + 40, 8);
  f[L_COUNT] = two(b + 60);
  f[L_ADDRESSES] = alloc(f[L_COUNT] * 8);
  while (i < f[L_COUNT]) {
    h = f[L_SECTIONS] + i * 64;
    if (four(h + 4) == 2) {
      f[L_SYMBOLS] = b + little(h + 24, 8);
      f[L_SYMBOL_COUNT] = little(h + 32, 8) / 24;
      h = f[L_SECTIONS] + four(h + 40) * 64;
      f[L_NAMES] = b + little(h + 24, 8);
    }
    i = i + 1;
  }
  if (file_count == FILES) fail("ld: too many files");
  files[file_count] = f;
  file_count = file_count + 1;
  return 0;
}

// The kinds of sections: LISTS are .ctors, or newer .init_array, pointers to what C++
// does before main, which must be all together
enum { CODE, DATA, LISTS, ZEROS };
long kind_of(long *f, char *h) {
  char *s = f[L_SECTIONS] + two(f[L_BYTES] + 62) * 64;
  if (four(h + 4) == 8) return ZEROS;
  s = f[L_BYTES] + little(s + 24, 8) + four(h);
  if (same(s, ".ctors", 6) || same(s, ".init_array", 11)) return LISTS;
  if (little(h + 8, 8) & 4) return CODE;
  return DATA;
}

// Gives every section that is kept its address: those of a kind, from one on
long lay(long kind, long at) {
  long i = 0;
  long j;
  long *f;
  long *a;
  char *h;
  long align;
  while (i < file_count) {
    f = files[i];
    a = f[L_ADDRESSES];
    j = 1;
    while (j < f[L_COUNT]) {
      h = f[L_SECTIONS] + j * 64;
      if (little(h + 8, 8) & 2) if (kind_of(f, h) == kind) {
        align = little(h + 48, 8);
        if (align > 1) at = at + align - 1 & -align;
        a[j] = at;
        at = at + little(h + 32, 8);
      }
      j = j + 1;
    }
    i = i + 1;
  }
  return at;
}

// A symbol: name 0, info 4, section 6, value 8, size 16
long define_all(long *f) {
  long i = 0;
  char *y;
  long *s;
  long *a = f[L_ADDRESSES];
  long *other;
  long section;
  long state;
  while (i < f[L_SYMBOL_COUNT]) {
    y = f[L_SYMBOLS] + i * 24;
    i = i + 1;
    if (y[4] >> 4 == 0) continue;
    section = two(y + 6);
    s = symbol(f[L_NAMES] + four(y));
    state = KNOWN;
    if (y[4] >> 4 == 2) state = WEAK;
    if (section == 0xFFF2) state = ROOM;
    if (section == 0) {
      if (state == KNOWN && !s[S_FROM]) s[S_FROM] = f;
      if (state == WEAK && !s[S_STATE]) if (!s[S_FROM]) { s[S_STATE] = WEAK; s[S_ADDRESS] = 0; }
      continue;
    }
    if (state == ROOM && s[S_STATE] == ROOM) {
      if (little(y + 16, 8) > s[S_SIZE]) s[S_SIZE] = little(y + 16, 8);
      if (little(y + 8, 8) > s[S_ALIGN]) s[S_ALIGN] = little(y + 8, 8);
      continue;
    }
    if (state == KNOWN && s[S_STATE] == KNOWN) {
      other = s[S_FROM];
      say(f[L_NAME], "defined again:", f[L_NAMES] + four(y));
      say(other[L_NAME], "that is where it was", "");
      fail("");
    }
    if (state < s[S_STATE] || state == s[S_STATE] && s[S_ADDRESS]) continue;
    s[S_STATE] = state;
    s[S_FROM] = f;
    if (state == ROOM) { s[S_SIZE] = little(y + 16, 8); s[S_ALIGN] = little(y + 8, 8); }
    else if (section == 0xFFF1) s[S_ADDRESS] = little(y + 8, 8);
    else s[S_ADDRESS] = a[section] + little(y + 8, 8);
  }
  return 0;
}

long make_room(long at) {       // for what has only a size
  long i = 0;
  long *id;
  long *s;
  while (i < NAMES) {
    id = names[i];
    while (id) {
      s = id[N_SYMBOL];
      if (s) if (s[S_STATE] == ROOM) {
        at = at + s[S_ALIGN] - 1 & -s[S_ALIGN];
        s[S_ADDRESS] = at;
        at = at + s[S_SIZE];
      }
      id = id[N_NEXT];
    }
    i = i + 1;
  }
  return at;
}

long known(char *name, long at) {
  long *s = symbol(name);
  s[S_STATE] = KNOWN;
  s[S_ADDRESS] = at;
  return 0;
}

long missing;
long address(long *f, long i) { // of the symbol with that number
  char *y = f[L_SYMBOLS] + i * 24;
  long *a = f[L_ADDRESSES];
  long *s;
  if (y[4] >> 4 == 0) return a[two(y + 6)] + little(y + 8, 8);
  s = symbol(f[L_NAMES] + four(y));
  if (s[S_STATE] == WANTED) {
    say(f[L_NAME], "nobody has", f[L_NAMES] + four(y));
    s[S_STATE] = KNOWN;
    missing = 1;
  }
  return s[S_ADDRESS];
}

// What to fill in: offset 0, kind 8, symbol 12, add 16
long fill(long *f, char *h) {
  char *b = f[L_BYTES];
  char *r = b + little(h + 24, 8);
  char *end = r + little(h + 32, 8);
  long *a = f[L_ADDRESSES];
  long section = four(h + 44);
  char *to;
  long v;
  long kind;
  char *at;
  if (!a[section]) return 0;
  to = f[L_SECTIONS] + section * 64;
  to = b + little(to + 24, 8);
  while (r < end) {
    v = address(f, four(r + 12)) + little(r + 16, 8);
    kind = four(r + 8);
    at = to + little(r, 8);
    if (kind == 1) set(at, v, 8);
    else {
      if (kind == 2 || kind == 4) v = v - a[section] - little(r, 8);
      else if (kind != 10 && kind != 11) { say(f[L_NAME], "a kind of address we do not know", ""); fail(""); }
      if (v < -0x80000000L || v > 0x7FFFFFFF) { say(f[L_NAME], "too far away", ""); fail(""); }
      set(at, v, 4);
    }
    r = r + 24;
  }
  return 0;
}

long written;
long out(long v, long n) {
  written = written + n;
  while (n) { put(v & 255); v = v >> 8; n = n - 1; }
  return 0;
}

long out_kind(long kind) {
  long i = 0;
  long j;
  long *f;
  long *a;
  char *h;
  char *b;
  long n;
  while (i < file_count) {
    f = files[i];
    a = f[L_ADDRESSES];
    j = 1;
    while (j < f[L_COUNT]) {
      h = f[L_SECTIONS] + j * 64;
      if (a[j]) if (kind_of(f, h) == kind) {
        while (BASE + written < a[j]) out(0, 1);
        b = f[L_BYTES] + little(h + 24, 8);
        n = little(h + 32, 8);
        written = written + n;
        while (n) { put(b[0]); b = b + 1; n = n - 1; }
      }
      j = j + 1;
    }
    i = i + 1;
  }
  return 0;
}

long main(long argc, char **argv) {
  long i = 2;
  long j;
  long *f;
  char *h;
  long data;
  long lists;
  long end;
  long end_all;
  long *start;
  if (argc < 3) fail("ld OUT IN...");
  while (i < argc) { open_object(argv[i]); i = i + 1; }
  data = lay(CODE, BASE + 176) + 4095 & -4096;
  lists = lay(DATA, data) + 7 & -8;
  end = lay(LISTS, lists);
  end_all = lay(ZEROS, end);
  i = 0;
  while (i < file_count) { define_all(files[i]); i = i + 1; }
  end_all = make_room(end_all);
  known("__first_begin", lists);
  known("__first_end", end);
  i = 0;
  while (i < file_count) {
    f = files[i];
    j = 1;
    while (j < f[L_COUNT]) {
      h = f[L_SECTIONS] + j * 64;
      if (four(h + 4) == 4) fill(f, h);
      j = j + 1;
    }
    i = i + 1;
  }
  start = symbol("_start");
  if (!start[S_ADDRESS]) { complain("ld: no _start\n"); missing = 1; }
  if (missing) fail("ld: something is missing");
  create(argv[1]);
  out(0x464C457F, 4); out(0x00010102, 4); out(0, 8);
  out(2, 2); out(62, 2); out(1, 4); out(start[S_ADDRESS], 8); out(64, 8); out(0, 8); out(0, 4);
  out(64, 2); out(56, 2); out(2, 2); out(0, 6);
  out(1, 4); out(5, 4); out(0, 8); out(BASE, 8); out(BASE, 8);
  out(data - BASE, 8); out(data - BASE, 8); out(4096, 8);
  out(1, 4); out(6, 4); out(data - BASE, 8); out(data, 8); out(data, 8);
  out(end - data, 8); out(end_all - data, 8); out(4096, 8);
  out_kind(CODE);
  while (BASE + written < data) out(0, 1);
  out_kind(DATA);
  out_kind(LISTS);
  return flush();
}
