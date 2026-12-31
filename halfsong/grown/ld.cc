// ld OUT [-shared] [-name N] [-entry S] [-loader PATH] [-map FILE] IN... [-if-needed IN...]
// Object files, and the libraries they use, to a program or a library that can be loaded
// anywhere. Everything is bound when it starts, so a call into a library is a jump through
// a table, and there is one list of what the loader has to fill in.
#include "base.h"

constexpr u64 PAGE = 4096;

struct Part;
struct Chunk;
struct File;
struct Library;

struct Symbol {
  Text name;                    // foo, or foo@V if only those who say so get it
  enum { WANTED, SHARED, ROOM, WEAKLY, HERE } state;    // each gives way to those after it
  u8 bind, type, see;
  bool strongly;                // wanted by someone who cannot do without
  Part *in;                     // or a number, if it is in none
  Chunk *edge;                  // the start of one of ours, or its end
  bool at_end;
  u64 value, size;
  File *from;
  Library *library;
  Text version;
  Symbol *is;                   // foo is foo@@V, unless there is a foo besides
  bool only;                    // and there is not: foo and foo@V are one place
  bool exported, hidden_version, dynamic;
  u32 number, version_number, name_at;
  u32 got, got_tp, got_gd, got_desc, plt;       // where each is, plus 1
};
Table<Symbol> symbols;

struct File {
  const char *name;
  const u8 *b;
  Header *h;
  u32 count;
  Sym *sym;
  u32 sym_count;
  const char *names;
  Part **parts;
  Symbol **symbols;
};
List<File *> files, spare;      // spare ones join only when someone wants them

struct Part {                   // one section of one file
  File *file;
  Header *h;
  Text name;
  const u8 *data;
  u64 size, align, at;
  Chunk *chunk;
  Rela *rela;
  u32 rela_count;
  bool dead;
};

struct Chunk {                  // one section of what we make
  Text name;
  int rank;
  u32 type;
  u64 flags, align, address, at, size, each;
  List<Part *> parts;
  Bytes out;                    // of those we write ourselves
  Chunk *link;
  u32 info, number, title;
};
Table<Chunk> chunks;

struct LibraryVersion { Text name; u32 number; };
struct Library { Text name; bool used; Table<LibraryVersion> versions; };
List<Library *> libraries;

// What the loader fills in: where, how, with what
struct Late { Chunk *in; u64 at; u32 type; Symbol *name, *to; i64 add; };
List<Late> late;

bool shared;
Text library_name, entry, loader;

// ---- versions: which names others can see, and as what

struct Pattern { Text name; u32 version; bool local; };
struct Version { Text name, parent; };
List<Version> versions;
Table<Pattern> exact;
List<Pattern> globs;
bool mapped;

bool matches(const char *p, const char *pe, const char *s, const char *se) {
  for (; p < pe; p++, s++) {
    if (*p == '*') {
      for (; s <= se; s++) if (matches(p + 1, pe, s, se)) return true;
      return false;
    }
    if (s == se) return false;
    if (*p == '[') {
      bool found = false, no = p[1] == '!' || p[1] == '^';
      for (p += 1 + no; p < pe && *p != ']'; p++) {
        if (p[1] == '-' && p[2] != ']') { found |= *s >= p[0] && *s <= p[2]; p += 2; }
        else found |= *s == *p;
      }
      if (found == no) return false;
    } else if (*p != '?' && *p != *s) return false;
  }
  return s == se;
}

void read_map(const char *name) {
  Text t = read_file(name);
  const char *p = t.at;
  mapped = true;
  auto word = [&] {
    for (;;) {
      while (*p && *p <= ' ') p++;
      if (*p == '#') while (*p && *p != '\n') p++;
      else if (*p == '/' && p[1] == '*') { p = strstr(p, "*/"); if (!p) fail("%s: a comment is not closed", name); p += 2; }
      else break;
    }
    const char *s = p;
    if (*p == '{' || *p == '}' || *p == ';' || *p == ':') p++;
    else while (*p > ' ' && *p != '{' && *p != '}' && *p != ';' && *p != ':') p++;
    return Text(s, p - s);
  };
  for (Text w = word(); w.size; w = word()) {
    Version v = {};
    if (!(w == "{")) { v.name = w; w = word(); }
    if (!(w == "{")) fail("%s: { was expected, not %.*s", name, int(w.size), w.at);
    u32 number = v.name.size ? versions.count + 2 : 1;
    bool local = false;
    for (w = word(); !(w == "}"); w = word()) {
      if (!w.size) fail("%s: it ends too early", name);
      if (w == ";" || w == ":") continue;
      if (w == "global" || w == "local") { local = w == "local"; continue; }
      if (w.find('*') < w.size || w.find('?') < w.size || w.find('[') < w.size) globs.add({w, number, local});
      else { Pattern &e = exact[w]; if (!e.version || e.local) e.version = number, e.local = local; }
    }
    w = word();
    if (!(w == ";")) { v.parent = w; word(); }
    if (v.name.size) versions.add(v);
  }
}
u32 version_called(Text t) {
  for (u32 i = 0; i < versions.count; i++) if (versions[i].name == t) return i + 2;
  fail("nobody speaks of version %.*s", int(t.size), t.at);
}

// ---- reading

bool defined(const Symbol *s) { return s->state >= Symbol::ROOM; }

void read_library(const char *name, const u8 *b) {
  FileHeader &f = *(FileHeader *)b;
  Header *h = (Header *)(b + f.sections), *dyn = nullptr, *sym = nullptr, *versym = nullptr, *verdef = nullptr;
  for (u32 i = 0; i < f.section_count; i++) {
    if (h[i].type == DYNAMIC) dyn = &h[i];
    if (h[i].type == DYNSYM) sym = &h[i];
    if (h[i].type == VERSYM) versym = &h[i];
    if (h[i].type == VERDEF) verdef = &h[i];
  }
  if (!dyn || !sym) fail("%s: a library without names", name);
  const char *names = (const char *)b + h[sym->link].at;
  Library *l = make<Library>();
  const char *slash = strrchr(name, '/');
  l->name = slash ? slash + 1 : name;
  for (u64 *d = (u64 *)(b + dyn->at); *d; d += 2) if (*d == 14) l->name = names + d[1];
  libraries.add(l);
  Text called[512] = {};
  if (verdef)
    for (const u8 *d = b + verdef->at;; d += get(d + 16, 4)) {
      u32 i = get(d + 4, 2);
      if (i < 512) called[i] = names + get(d + get(d + 12, 4), 4);
      if (!get(d + 16, 4)) break;
    }
  Sym *y = (Sym *)(b + sym->at);
  u16 *v = versym ? (u16 *)(b + versym->at) : nullptr;
  for (u32 i = sym->info; i < sym->size / sizeof(Sym); i++) {
    if (!y[i].section || y[i].info >> 4 == LOCAL) continue;
    u32 number = v ? v[i] & 0x7FFF : 1;
    Text n = names + y[i].name, version = number > 1 && number < 512 ? called[number] : Text();
    auto offer = [&](Text key) {
      Symbol &s = symbols[key];
      if (s.state != Symbol::WANTED) return;
      s.state = Symbol::SHARED;
      s.type = y[i].info & 15;
      s.size = y[i].size;
      s.library = l;
      s.version = version;
    };
    if (version.size) offer(join(n, "@", version));
    if (!v || !(v[i] & 0x8000)) offer(n);
  }
}

struct Group { Text name; File *kept; };
Table<Group> groups;

File *open_object(const char *name, const u8 *b) {
  FileHeader &e = *(FileHeader *)b;
  File *f = make<File>();
  f->name = name;
  f->b = b;
  f->h = (Header *)(b + e.sections);
  f->count = e.section_count ? e.section_count : f->h[0].size;
  for (u32 i = 0; i < f->count; i++)
    if (f->h[i].type == SYMTAB) {
      f->sym = (Sym *)(b + f->h[i].at);
      f->sym_count = f->h[i].size / sizeof(Sym);
      f->names = (const char *)b + f->h[f->h[i].link].at;
    }
  return f;
}

// foo@@V is foo, and foo@V too; foo@V is only that
struct Named { Text key; Text base, version; bool whole; };
Named read_name(Text n) {
  u32 at = n.find('@');
  if (at == n.size) return {n, n};
  bool whole = n[at + 1] == '@';
  Text v = n.from(at + 1 + whole);
  return {join(n.upto(at), "@", v), n.upto(at), v, whole};
}

void join_in(File *f) {
  FileHeader &e = *(FileHeader *)f->b;
  files.add(f);
  f->parts = make<Part *>(f->count);
  f->symbols = make<Symbol *>(f->sym_count);
  u32 titles = e.names == 0xFFFF ? f->h[0].link : e.names;
  const char *title = (const char *)f->b + f->h[titles].at;
  bool *dead = make<bool>(f->count);
  for (u32 i = 0; i < f->count; i++) {
    Header &h = f->h[i];
    if (h.type != GROUP) continue;
    u32 *m = (u32 *)(f->b + h.at);
    Sym &y = f->sym[h.info];
    Text n = (y.info & 15) == SECTION ? title + f->h[y.section].name : f->names + y.name;
    Group &g = groups[n];
    if (!g.kept) g.kept = f;
    else if (m[0] & 1) for (u32 k = 1; k < h.size / 4; k++) dead[m[k]] = true;
  }
  for (u32 i = 1; i < f->count; i++) {
    Header &h = f->h[i];
    if (h.type == RELA) {
      if (Part *p = f->parts[h.info]) { p->rela = (Rela *)(f->b + h.at); p->rela_count = h.size / sizeof(Rela); }
      continue;
    }
    Text n = title + h.name;
    if (!(h.flags & ALLOC) || h.type == GROUP || n == ".note.gnu.property") continue;
    Part *p = f->parts[i] = make<Part>();
    *p = {f, &h, n, f->b + h.at, h.size, h.align ? h.align : 1};
    p->dead = dead[i];
  }
  for (u32 i = 1; i < f->sym_count; i++) {
    Sym &y = f->sym[i];
    int bind = y.info >> 4;
    Part *in = y.section && y.section < 0xFF00 ? f->parts[y.section] : nullptr;
    if (bind == LOCAL) {
      Symbol *s = f->symbols[i] = make<Symbol>();
      s->name = f->names + y.name;
      s->state = Symbol::HERE;
      s->type = y.info & 15;
      s->see = HIDDEN;
      s->in = in;
      s->value = y.value;
      s->size = y.size;
      s->from = f;
      continue;
    }
    Named n = read_name(f->names + y.name);
    Symbol &s = symbols[n.key];
    f->symbols[i] = &s;
    if (y.other & 3 && (!s.see || (y.other & 3) < s.see)) s.see = y.other & 3;
    if (!y.section || (in && in->dead) || (y.section < 0xFF00 && !in)) {
      if (bind != WEAK) s.strongly = true;
      if (!defined(&s) && (!s.bind || s.bind == WEAK)) s.bind = bind;
      if (!s.type) s.type = y.info & 15;
      continue;
    }
    auto state = y.section == IN_COMMON ? Symbol::ROOM : bind == WEAK ? Symbol::WEAKLY : Symbol::HERE;
    if (state == Symbol::ROOM && s.state == state) {
      if (y.size > s.size) s.size = y.size;
      if (y.value > s.value) s.value = y.value;
      continue;
    }
    if (state == Symbol::HERE && s.state == state && bind != UNIQUE)
      fail("%s: %.*s is in %s already", f->name, int(s.name.size), s.name.at, s.from->name);
    if (s.state >= state) continue;
    s.state = state;
    s.bind = bind;
    s.type = y.info & 15;
    s.in = in;
    s.value = y.value;
    s.size = y.size;
    s.from = f;
    s.version = n.version;
    s.hidden_version = n.version.size && !n.whole;
    if (n.whole) symbols[n.base].is = &s;
  }
  // Whoever says foo, where that is known to others only as foo@V, means what they know: a
  // program may have one of its own
  for (u32 i = 1; i < f->sym_count; i++) {
    Symbol *s = f->symbols[i];
    if (!s->hidden_version || s->from != f) continue;
    Symbol *plain = symbols.find(s->name.upto(s->name.find('@')));
    if (plain && !plain->is && plain->from == f && plain->state == Symbol::HERE && plain->in == s->in && plain->value == s->value) { plain->is = s; plain->only = true; }
  }
}

Symbol *real(Symbol *s) { return s->is && (s->only || !defined(s)) ? s->is : s; }

void read_input(const char *name, bool if_needed) {
  const u8 *b = (const u8 *)read_file(name).at;
  FileHeader &e = *(FileHeader *)b;
  if (get(b, 4) != 0x464C457F || e.machine != 62) fail("%s: not an object file", name);
  if (e.type == 3) return read_library(name, b);
  if (e.type != 1) fail("%s: a program cannot go into another", name);
  File *f = open_object(name, b);
  if (if_needed) spare.add(f); else join_in(f);
}

void join_spare() {
  for (bool more = true; more;) {
    more = false;
    for (File *&f : spare) {
      if (!f) continue;
      for (u32 i = 1; i < f->sym_count; i++) {
        Sym &y = f->sym[i];
        if (!y.section || y.info >> 4 == LOCAL || y.section == IN_COMMON) continue;
        Symbol *s = symbols.find(read_name(f->names + y.name).key);
        if (!s || real(s)->state != Symbol::WANTED || !s->strongly) continue;
        join_in(f);
        f = nullptr;
        more = true;
        break;
      }
    }
  }
}

// ---- which section goes where

// Those of one kind follow each other: what is only read, code, what is read-only once the
// loader is done with it, and what changes. .text.hot and the like go with .text, but the
// more particular .data.rel.ro is not .data
constexpr int CODE = 20, FIXED = 30, CHANGING = 40;
struct Home { Text name; int rank; bool alone; };
constexpr Home homes[] = {
  {".interp", 0}, {".note", 1, true}, {".hash", 2}, {".gnu.hash", 3}, {".dynsym", 4}, {".dynstr", 5}, {".gnu.version_d", 7}, {".gnu.version_r", 8}, {".gnu.version", 6}, {".rela.dyn", 9},
  {".rodata", 10}, {".gcc_except_table", 11}, {".eh_frame_hdr", 12}, {".eh_frame", 13}, {".init_array", 33}, {".init", 20}, {".plt", 21}, {".text", 22}, {".fini_array", 34}, {".fini", 24},
  {".tdata", 30}, {".tbss", 31}, {".preinit_array", 32}, {".data.rel.ro", 35}, {".dynamic", 36}, {".got", 37}, {".data", 40}, {".bss", 42}};

Chunk *chunk(Text name, u32 type, u64 flags, u64 align = 1) {
  Text home = name;
  int rank = flags & WRITE ? 41 : flags & EXEC ? 23 : 11;
  auto kind = [](int rank) { return rank < CODE ? 0 : rank < FIXED ? 1 : 2; };
  for (auto &h : homes)
    if (name.starts(h.name) && (name.size == h.name.size || name[h.name.size] == '.') && kind(rank) == kind(h.rank)) {
      rank = h.rank;
      if (!h.alone) home = h.name;
      break;
    }
  Chunk &c = chunks[home];
  if (!c.type) c.rank = rank, c.type = type;
  if (c.type == NOBITS) c.type = type;
  c.flags |= flags & (WRITE | ALLOC | EXEC | TLS);
  if (align > c.align) c.align = align;
  return &c;
}

u32 priority(Text n) {
  u32 dot = n.size;
  while (dot && n[dot - 1] >= '0' && n[dot - 1] <= '9') dot--;
  return dot == n.size || n[dot - 1] != '.' ? 65536 : strtoul(n.at + dot, nullptr, 10);
}

template <class T, class F> void sort(List<T> &l, F less) {     // those that are equal stay as they were
  if (l.count < 2) return;
  T *a = l.at, *b = make<T>(l.count);
  for (u32 w = 1; w < l.count; w *= 2) {
    for (u32 i = 0; i < l.count; i += 2 * w) {
      u32 m = i + w < l.count ? i + w : l.count, e = i + 2 * w < l.count ? i + 2 * w : l.count, x = i, y = m;
      for (u32 k = i; k < e; k++) b[k] = x < m && (y >= e || !less(a[y], a[x])) ? a[x++] : a[y++];
    }
    T *t = a; a = b; b = t;
  }
  l.at = a;
  l.room = l.count;
}

// ---- how to undo what a function did, one record at a time: those of functions that were
// left out go too, and what many share is kept once

struct Piece { Part *part; u32 from, size, at; Piece *shared; Rela *rela; u32 rela_count; };
struct Same { Text name; Piece *piece; };
Table<Same> same;
List<Piece *> pieces;
u32 function_count;

void read_unwind(Part *p) {
  List<Rela> relas = {p->rela, p->rela_count, p->rela_count};
  sort(relas, [](const Rela &a, const Rela &b) { return a.at < b.at; });
  p->rela = relas.at;
  u32 r = 0;
  Table<Same> by_place;
  auto key = [](u32 at) { char *s = make<char>(4); set((u8 *)s, at, 4); return Text(s, 4); };
  for (u32 at = 0; at + 4 <= p->size;) {
    u32 size = get(p->data + at, 4) + 4;
    if (size == 4) break;
    if (size > p->size - at) fail("%s: .eh_frame is broken", p->file->name);
    while (r < relas.count && relas[r].at < at) r++;
    Piece *x = make<Piece>();
    *x = {p, at, size, 0, nullptr, &relas[r]};
    while (r < relas.count && relas[r].at < at + size) r++, x->rela_count++;
    u32 back = get(p->data + at + 4, 4);
    if (!back) {
      Text full = {(const char *)p->data + at, size};
      for (u32 i = 0; i < x->rela_count; i++) {
        Symbol *s = real(p->file->symbols[x->rela[i].symbol]);
        full = join(full, {(char *)&s, 8}, {(char *)&x->rela[i].add, 8});
      }
      Same &s = same[full];
      if (!s.piece) { s.piece = x; pieces.add(x); }
      by_place[key(at)].piece = s.piece;
    } else if (x->rela_count) {
      Symbol *s = p->file->symbols[x->rela[0].symbol];
      Sym &y = p->file->sym[x->rela[0].symbol];
      Part *in = y.section && y.section < 0xFF00 ? p->file->parts[y.section] : nullptr;
      (void)s;
      if (in && !in->dead) {
        Same *c = by_place.find(key(at + 4 - back));
        if (!c) fail("%s: .eh_frame is broken", p->file->name);
        x->shared = c->piece;
        pieces.add(x);
        function_count++;
      }
    }
    at += size;
  }
}

// ---- what has to go through a table, or be left to the loader

Chunk *got, *plt, *rela, *dynamic;

bool elsewhere(const Symbol *s) {       // someone else may have the last word on where it is
  if (s->state == Symbol::SHARED) return true;
  if (!defined(s)) return shared && !s->see;
  return shared && s->exported && !s->see;
}
bool nowhere(const Symbol *s) { return !defined(s) && s->state != Symbol::SHARED; }
bool is_number(const Symbol *s) { return defined(s) && !s->in && !s->edge && s->state != Symbol::ROOM; }

u32 slot(u32 n = 1) { u32 at = got->out.count; got->out.fill(8 * n); return at; }
void fill_late(Chunk *in, u64 at, u32 type, Symbol *name, Symbol *to = nullptr, i64 add = 0) {
  if (name) name->dynamic = true;
  late.add({in, at, type, name, to, add});
}

struct Later { u32 at; Symbol *s; bool thread; };       // of the table, and known only once all has a place
List<Later> later;

u32 got_of(Symbol *s) {
  if (s->got) return s->got - 1;
  u32 at = slot();
  s->got = at + 1;
  if (elsewhere(s)) fill_late(got, at, R_GLOB_DAT, s);
  else if (s->type == IFUNC) fill_late(got, at, R_IRELATIVE, nullptr, s);
  else if (is_number(s) || nowhere(s)) later.add({at, s});
  else fill_late(got, at, R_RELATIVE, nullptr, s);
  return at;
}
void plt_of(Symbol *s) {
  if (s->plt) return;
  u32 at = got_of(s);
  s->plt = plt->out.count + 1;
  plt->out.put(0x25FF, 2);      // jmp *(%rip), and two bytes to make it even
  plt->out.put(at, 4);
  plt->out.put(0x9066, 2);
}

u32 module_slot;                // of the threads' memory of this very library, plus 1
bool fixed_threads;             // it wants its place among the threads' memory from the start

bool relaxes(const Symbol *s) { return !elsewhere(s) && s->type != IFUNC && !is_number(s) && !nowhere(s); }

void want(Part *p, const Rela &r, Symbol *s) {
  auto name = [&] { return s->name.size ? s->name : Text("a place"); };
  auto complain = [&](const char *what) { Text n = name(); fail("%s: %.*s: %s (%d at %lx of %.*s)", p->file->name, int(n.size), n.at, what, r.type, r.at, int(p->name.size), p->name.at); };
  if (nowhere(s) && s->strongly) complain("nobody has it");
  switch (r.type) {
  case R_NONE: case R_TLSDESC_CALL: case R_DTPOFF32: case R_GOTPC32: case R_GOTOFF64: case R_SIZE32: case R_SIZE64: case R_DTPOFF64: return;
  case R_64:
    if (elsewhere(s)) fill_late(p->chunk, p->at + r.at, R_64, s, nullptr, r.add);
    else if (is_number(s) || nowhere(s)) return;
    else fill_late(p->chunk, p->at + r.at, s->type == IFUNC ? R_IRELATIVE : R_RELATIVE, nullptr, s, r.add);
    if (!(p->h->flags & WRITE)) complain("an address in what cannot be written to");
    return;
  case R_32: case R_32S: case R_16: case R_8:
    if (!is_number(s) && !nowhere(s)) complain("an address that does not fit");
    return;
  case R_PC32: case R_PLT32: case R_PC64: case R_PC8: case R_PC16:
    if (nowhere(s) && !elsewhere(s)) return;
    if (elsewhere(s) || s->type == IFUNC) {
      if (s->type != FUNC && s->type != IFUNC && s->type != NOTYPE) complain("it may be in another library, and must be asked for through the table");
      plt_of(s);
    }
    return;
  case R_GOTPCRELX: case R_REX_GOTPCRELX: {
    const u8 *c = p->data + r.at - 2;
    if (relaxes(s) && (c[0] == 0x8B || (c[0] == 0xFF && (c[1] == 0x15 || c[1] == 0x25)))) return;
    [[fallthrough]];
  }
  case R_GOTPCREL: got_of(s); return;
  case R_GOTTPOFF:
    if (shared) fixed_threads = true;
    if (s->got_tp) return;
    s->got_tp = slot() + 1;
    if (elsewhere(s)) fill_late(got, s->got_tp - 1, R_TPOFF64, s);
    else if (shared) fill_late(got, s->got_tp - 1, R_TPOFF64, nullptr, s);
    else later.add({s->got_tp - 1, s, true});
    return;
  case R_TPOFF32: case R_TPOFF64: if (shared) complain("only a program knows that"); return;
  case R_TLSGD:
    if (s->got_gd) return;
    s->got_gd = slot(2) + 1;
    fill_late(got, s->got_gd - 1, R_DTPMOD64, elsewhere(s) ? s : nullptr);
    if (elsewhere(s)) fill_late(got, s->got_gd + 7, R_DTPOFF64, s);
    else later.add({s->got_gd + 7, s});
    return;
  case R_TLSLD: if (!module_slot) { module_slot = slot(2) + 1; fill_late(got, module_slot - 1, R_DTPMOD64, nullptr); } return;
  case R_GOTPC32_TLSDESC:
    if (s->got_desc) return;
    s->got_desc = slot(2) + 1;
    fill_late(got, s->got_desc - 1, R_TLSDESC, elsewhere(s) ? s : nullptr, elsewhere(s) ? nullptr : s);
    return;
  default: complain("a kind of address we do not know");
  }
}

// ---- once all has a place

u64 thread_start, thread_end;   // the threads' memory; its end is what they count back from

u64 address(const Symbol *s) {
  if (s->edge) return s->edge->address + (s->at_end ? s->edge->size : 0);
  if (s->in) return s->in->dead ? 0 : s->in->chunk->address + s->in->at + s->value;
  return defined(s) ? s->value : 0;
}

void apply(const File *f, Text where, u8 *to, u64 place, const Rela &r, Symbol *s) {
  u64 a = address(s), G = got->address;
  auto put = [&](i64 v, u32 n, bool is_signed) {
    if (n < 8 && (is_signed ? v != (n == 4 ? i64(int(v)) : n == 2 ? i64(short(v)) : i64((signed char)v)) : u64(v) >> 8 * n))
      fail("%s: %.*s is too far from %.*s (%d)", f->name, int(s->name.size), s->name.at, int(where.size), where.at, r.type);
    set(to, v, n);
  };
  switch (r.type) {
  case R_NONE: case R_TLSDESC_CALL: return;
  case R_64: if (is_number(s)) put(a + r.add, 8, false); return;
  case R_32: return put(a + r.add, 4, false);
  case R_32S: return put(a + r.add, 4, true);
  case R_16: return put(a + r.add, 2, false);
  case R_8: return put(a + r.add, 1, false);
  case R_PC32: case R_PLT32: case R_PC64: case R_PC16: case R_PC8:
    if (s->plt) a = plt->address + s->plt - 1;
    else if (nowhere(s)) a = place - r.add;     // nobody will go there
    return put(a + r.add - place, r.type == R_PC64 ? 8 : r.type == R_PC16 ? 2 : r.type == R_PC8 ? 1 : 4, true);
  case R_GOTPCRELX: case R_REX_GOTPCRELX:
    if (relaxes(s)) {
      if (to[-2] == 0x8B) { to[-2] = 0x8D; return put(a + r.add - place, 4, true); }     // mov from the table: lea instead
      if (to[-2] == 0xFF && to[-1] == 0x15) { to[-2] = 0x67; to[-1] = 0xE8; return put(a + r.add - place, 4, true); }
      if (to[-2] == 0xFF && to[-1] == 0x25) { to[-2] = 0xE9; put(a + r.add - place + 1, 4, true); memmove(to - 1, to, 4); to[3] = 0x90; return; }
    }
    [[fallthrough]];
  case R_GOTPCREL: return put(G + s->got - 1 + r.add - place, 4, true);
  case R_GOTTPOFF: return put(G + s->got_tp - 1 + r.add - place, 4, true);
  case R_TLSGD: return put(G + s->got_gd - 1 + r.add - place, 4, true);
  case R_TLSLD: return put(G + module_slot - 1 + r.add - place, 4, true);
  case R_GOTPC32_TLSDESC: return put(G + s->got_desc - 1 + r.add - place, 4, true);
  case R_DTPOFF32: return put(a - thread_start + r.add, 4, true);
  case R_DTPOFF64: return put(a - thread_start + r.add, 8, true);
  case R_TPOFF32: return put(a - thread_end + r.add, 4, true);
  case R_TPOFF64: return put(a - thread_end + r.add, 8, true);
  case R_GOTPC32: return put(G + r.add - place, 4, true);
  case R_GOTOFF64: return put(a + r.add - G, 8, true);
  case R_SIZE32: return put(s->size + r.add, 4, false);
  case R_SIZE64: return put(s->size + r.add, 8, false);
  }
}

u32 old_hash(Text t) {
  u32 h = 0;
  for (u32 i = 0; i < t.size; i++) {
    h = (h << 4) + u8(t.at[i]);
    u32 g = h & 0xF0000000;
    h = (h ^ g >> 24) & ~g;
  }
  return h;
}
Text base_of(const Symbol *s) { return s->name.upto(s->name.find('@')); }

int main(int argc, char **argv) {
  running_as = "ld";
  if (argc < 3) fail("ld OUT [-shared] [-name N] [-entry S] [-loader PATH] [-map FILE] IN... [-if-needed IN...]");
  bool if_needed = false;
  for (int i = 2; i < argc; i++) {
    Text a = argv[i];
    if (a[0] != '-') { read_input(argv[i], if_needed); continue; }
    if (a == "-shared") { shared = true; continue; }
    if (a == "-if-needed") { if_needed = true; continue; }
    if (++i == argc) fail("%s: of what?", argv[i - 1]);
    if (a == "-name") library_name = argv[i];
    else if (a == "-entry") entry = argv[i];
    else if (a == "-loader") loader = argv[i];
    else if (a == "-map") read_map(argv[i]);
    else fail("%s: no such option", argv[i - 1]);
  }
  if (!shared && !entry.size) entry = "_start";
  if (entry.size) symbols[entry].strongly = true;
  join_spare();

  // what is in the file, besides what it was given
  auto ours = [](Text n, u32 type, u64 flags, u64 align, u64 each = 0) { Chunk *c = chunk(n, type, flags, align); c->each = each; return c; };
  if (loader.size) ours(".interp", PROGBITS, ALLOC, 1)->out.text(loader);
  Chunk *hash = ours(".hash", HASH, ALLOC, 8, 4), *gnu_hash = ours(".gnu.hash", GNU_HASH, ALLOC, 8), *dynsym = ours(".dynsym", DYNSYM, ALLOC, 8, 24), *dynstr = ours(".dynstr", STRTAB, ALLOC, 1);
  Chunk *versym = ours(".gnu.version", VERSYM, ALLOC, 2, 2), *verdef = ours(".gnu.version_d", VERDEF, ALLOC, 8), *verneed = ours(".gnu.version_r", VERNEED, ALLOC, 8);
  Chunk *hdr = ours(".eh_frame_hdr", PROGBITS, ALLOC, 4), *unwind = ours(".eh_frame", PROGBITS, ALLOC, 8);
  rela = ours(".rela.dyn", RELA, ALLOC, 8, 24);
  plt = ours(".plt", PROGBITS, ALLOC | EXEC, 16);
  dynamic = ours(".dynamic", DYNAMIC, ALLOC | WRITE, 8, 16);
  got = ours(".got", PROGBITS, ALLOC | WRITE, 8, 8);

  for (File *f : files)
    for (u32 i = 1; i < f->count; i++) {
      Part *p = f->parts[i];
      if (!p || p->dead) continue;
      p->chunk = chunk(p->name, p->h->type, p->h->flags, p->align);
      if (p->chunk == unwind) read_unwind(p);
      else p->chunk->parts.add(p);
    }
  Table<Chunk> &all = chunks;
  for (const char *n : (const char *[]){".init_array", ".fini_array", ".preinit_array"})
    if (Chunk *c = all.find(n)) sort(c->parts, [](Part *a, Part *b) { return priority(a->name) < priority(b->name); });
  for (u32 i = 0; i < symbols.all.count; i++) {
    Symbol *s = symbols.all[i];
    if (s->state != Symbol::ROOM) continue;
    Part *p = make<Part>();
    Header *h = make<Header>();
    h->type = NOBITS;
    h->flags = ALLOC | WRITE;
    *p = {s->from, h, ".bss", nullptr, s->size, s->value ? s->value : 1};
    p->chunk = chunk(".bss", NOBITS, h->flags, p->align);
    p->chunk->parts.add(p);
    s->in = p;
    s->value = 0;
    s->state = Symbol::HERE;
  }

  // the edges of things, for those who ask
  auto edge = [&](Text name, Chunk *c, bool end) {
    Symbol *s = symbols.find(name);
    if (!s || defined(s)) return;
    s->see = HIDDEN;
    s->state = Symbol::HERE;
    s->type = NOTYPE;
    s->edge = c;
    s->at_end = end;
  };
  Chunk *front = make<Chunk>();         // the very start of it all
  edge("__ehdr_start", front, false); edge("__executable_start", front, false); edge("__dso_handle", got, false);
  edge("_DYNAMIC", dynamic, false); edge("_GLOBAL_OFFSET_TABLE_", got, false); edge("__GNU_EH_FRAME_HDR", hdr, false);
  for (Chunk *c : all.all) {
    Text n = c->name;
    if (n == ".init_array" || n == ".fini_array" || n == ".preinit_array") { edge(join("__", n.from(1), "_start"), c, false); edge(join("__", n.from(1), "_end"), c, true); }
    if (n[0] != '.') { edge(join("__start_", n), c, false); edge(join("__stop_", n), c, true); }
  }
  Chunk *last_data = nullptr, *last_code = all.find(".text");
  for (Chunk *c : all.all) if (c->rank >= FIXED && c->rank < 42 && (!last_data || c->rank >= last_data->rank)) last_data = c;
  Chunk *bss = chunk(".bss", NOBITS, ALLOC | WRITE);
  for (Text n : (Text[]){"_end", "end"}) edge(n, bss, true);
  for (Text n : (Text[]){"_edata", "edata"}) edge(n, last_data, true);
  edge("__bss_start", bss, false);
  if (last_code) for (Text n : (Text[]){"_etext", "etext", "__etext"}) edge(n, last_code, true);
  for (Text n : (Text[]){"__preinit_array_start", "__preinit_array_end", "__init_array_start", "__init_array_end", "__fini_array_start", "__fini_array_end"}) edge(n, front, false);

  for (Chunk *c : all.all)
    for (Part *p : c->parts) { p->at = (c->size + p->align - 1) & -p->align; c->size = p->at + p->size; }

  // who can be seen from outside, and as what
  for (Symbol *s : symbols.all) {
    if (!defined(s) || s->see == HIDDEN || s->see == INTERNAL || s->edge) continue;
    if (!shared) continue;
    if (s->version.size) { s->version_number = version_called(s->version); s->exported = true; continue; }
    s->version_number = 1;
    s->exported = true;
    if (!mapped) continue;
    Pattern *best = exact.find(s->name);
    if (!best)
      for (Pattern &g : globs)  // the last to name it, but a mere * only if nobody else does
        if (matches(g.name.at, g.name.at + g.name.size, s->name.at, s->name.at + s->name.size))
          if (!best || !(g.name == "*") || best->name == "*") best = &g;
    if (!best) continue;
    if (best->local) { s->exported = false; continue; }
    s->version_number = best->version;
    if (best->version > 1)      // it was said more exactly
      if (Symbol *v = symbols.find(join(s->name, "@", versions[best->version - 2].name)); v && defined(v)) s->exported = false;
    if (s->is) s->exported = false;
  }

  for (Chunk *c : all.all)
    for (Part *p : c->parts)
      for (u32 i = 0; i < p->rela_count; i++) want(p, p->rela[i], real(p->file->symbols[p->rela[i].symbol]));
  for (Piece *x : pieces)
    for (u32 i = 0; i < x->rela_count; i++) want(x->part, x->rela[i], real(x->part->file->symbols[x->rela[i].symbol]));

  // the names the loader sees: those we want first, then ours, in the order their table needs
  List<Symbol *> seen;
  for (Symbol *s : symbols.all) if (s->dynamic && !defined(s)) seen.add(s);
  u32 wanted = seen.count + 1;
  List<Symbol *> given;
  for (Symbol *s : symbols.all) if (s->exported) given.add(s);
  u32 buckets = given.count / 4 | 1;
  sort(given, [&](Symbol *a, Symbol *b) { return base_of(a).hash() % buckets < base_of(b).hash() % buckets; });
  for (Symbol *s : given) seen.add(s);
  dynstr->out.add(0);
  for (u32 i = 0; i < seen.count; i++) { seen[i]->number = i + 1; seen[i]->name_at = dynstr->out.text(base_of(seen[i])); }
  dynsym->out.fill((seen.count + 1) * 24);

  u32 next = versions.count + 2, needed_count = 0;
  for (Symbol *s : seen) if (s->state == Symbol::SHARED) {
    s->library->used = true;
    if (s->version.size) { LibraryVersion &v = s->library->versions[s->version]; if (!v.number) v.number = next++; s->version_number = v.number; }
    else s->version_number = 1;
  }
  Bytes &d = verdef->out, &n = verneed->out;
  if (versions.count) {
    auto define = [&](u32 flags, u32 number, Text name, Text parent, bool last) {
      u32 size = 20 + (parent.size ? 16 : 8);
      d.put(1, 2); d.put(flags, 2); d.put(number, 2); d.put(parent.size ? 2 : 1, 2); d.put(old_hash(name), 4); d.put(20, 4); d.put(last ? 0 : size, 4);
      d.put(dynstr->out.text(name), 4); d.put(parent.size ? 8 : 0, 4);
      if (parent.size) { d.put(dynstr->out.text(parent), 4); d.put(0, 4); }
    };
    define(1, 1, library_name, {}, false);
    for (u32 i = 0; i < versions.count; i++) define(0, i + 2, versions[i].name, versions[i].parent, i + 1 == versions.count);
  }
  Library *last_needed = nullptr;
  for (Library *l : libraries) if (l->used && l->versions.all.count) last_needed = l, needed_count++;
  for (Library *l : libraries) {
    u32 k = l->versions.all.count;
    if (!l->used || !k) continue;
    n.put(1, 2); n.put(k, 2); n.put(dynstr->out.text(l->name), 4); n.put(16, 4); n.put(l == last_needed ? 0 : 16 + 16 * k, 4);
    for (u32 i = 0; i < k; i++) {
      LibraryVersion *v = l->versions.all[i];
      n.put(old_hash(v->name), 4); n.put(0, 2); n.put(v->number, 2); n.put(dynstr->out.text(v->name), 4); n.put(i + 1 == k ? 0 : 16, 4);
    }
  }
  bool versioned = d.count || n.count;
  if (versioned) { versym->out.put(0, 2); for (Symbol *s : seen) versym->out.put(s->state == Symbol::WANTED ? 1 : s->version_number | (s->hidden_version ? 0x8000 : 0), 2); }
  verdef->info = versions.count ? versions.count + 1 : 0;
  verneed->info = needed_count;

  Bytes &old = hash->out, &g = gnu_hash->out;
  u32 old_buckets = seen.count / 2 | 1;
  old.put(old_buckets, 4); old.put(seen.count + 1, 4);
  old.fill((old_buckets + seen.count + 1) * 4);
  for (u32 i = seen.count; i; i--) {
    u8 *b = old.at + 8 + old_hash(base_of(seen[i - 1])) % old_buckets * 4;
    set(old.at + 8 + (old_buckets + i) * 4, get(b, 4), 4);
    set(b, i, 4);
  }
  u32 words = 1;
  while (words * 8 < given.count) words *= 2;
  g.put(buckets, 4); g.put(wanted, 4); g.put(words, 4); g.put(26, 4);
  g.fill(words * 8 + buckets * 4 + given.count * 4);
  for (u32 i = 0; i < given.count; i++) {
    u32 h = base_of(given[i]).hash(), b = h % buckets;
    ((u64 *)(g.at + 16))[h / 64 % words] |= 1ul << h % 64 | 1ul << (h >> 26) % 64;
    u32 *bucket = (u32 *)(g.at + 16 + words * 8), *chain = bucket + buckets;
    if (!bucket[b]) bucket[b] = wanted + i;
    bool last = i + 1 == given.count || base_of(given[i + 1]).hash() % buckets != b;
    chain[i] = (h & ~1u) | last;
  }

  sort(late, [](const Late &a, const Late &b) { auto r = [](u32 t) { return t == R_RELATIVE ? 0 : t == R_IRELATIVE ? 2 : 1; }; return r(a.type) < r(b.type); });
  rela->out.fill(late.count * 24);
  u32 unwind_size = 0;
  for (Piece *x : pieces) { x->at = unwind_size; unwind_size += x->size; }
  if (pieces.count) { unwind->out.fill(unwind_size + 4); hdr->out.fill(12 + 8 * function_count); }

  // how it is to be loaded
  struct Entry { u64 tag; Chunk *c; u64 v; };
  List<Entry> entries;
  auto say = [&](u64 tag, u64 v) { entries.add({tag, nullptr, v}); };
  auto at = [&](u64 tag, Chunk *c) { entries.add({tag, c, 0}); };
  auto array = [&](Text name, u64 tag, u64 size_tag) { if (Chunk *c = all.find(name); c && c->parts.count) { at(tag, c); entries.add({size_tag, c, 1}); } };
  auto function = [&](Text name, u64 tag) { if (Symbol *s = symbols.find(name); s && defined(s) && s->in) entries.add({tag, (Chunk *)s, 2}); };
  for (Library *l : libraries) if (l->used) say(1, dynstr->out.text(l->name));
  if (library_name.size) say(14, dynstr->out.text(library_name));
  function("_init", 12);
  function("_fini", 13);
  if (!shared) array(".preinit_array", 32, 33);
  array(".init_array", 25, 27);
  array(".fini_array", 26, 28);
  at(4, hash); at(0x6FFFFEF5, gnu_hash); at(5, dynstr); at(6, dynsym);
  entries.add({10, dynstr, 1});
  say(11, 24);
  if (!shared) say(21, 0);
  if (late.count) {
    u32 k = 0;
    while (k < late.count && late[k].type == R_RELATIVE) k++;
    at(7, rela); say(8, late.count * 24); say(9, 24); say(0x6FFFFFF9, k);
  }
  say(30, 8 | (fixed_threads ? 16 : 0));
  say(0x6FFFFFFB, 1 | (shared ? 0 : 0x08000000));
  if (versioned) at(0x6FFFFFF0, versym);
  if (d.count) { at(0x6FFFFFFC, verdef); say(0x6FFFFFFD, versions.count + 1); }
  if (n.count) { at(0x6FFFFFFE, verneed); say(0x6FFFFFFF, needed_count); }
  say(0, 0);
  dynamic->out.fill(entries.count * 16);

  // where everything goes
  sort(all.all, [](Chunk *a, Chunk *b) { return a->rank < b->rank; });
  List<Chunk *> kept;
  for (Chunk *c : all.all) {
    if (c->out.count) c->size = c->out.count;
    if (c->size || c == bss) kept.add(c);
  }
  if (Chunk *a = all.find(".tdata"), *b = all.find(".tbss"); a && b && b->align > a->align) a->align = b->align;
  auto group = [](Chunk *c) { return c->rank < CODE ? 0 : c->rank < FIXED ? 1 : c->rank < CHANGING ? 2 : 3; };
  Chunk *notes[8]; u32 note_count = 0;
  Chunk *tdata = nullptr, *tbss = nullptr;
  bool has[4] = {true};
  for (Chunk *c : kept) {
    has[group(c)] = true;
    if (c->type == NOTE && note_count < 8) notes[note_count++] = c;
    if (c->name == ".tdata") tdata = c;
    if (c->name == ".tbss") tbss = c;
  }
  bool threads = tdata || tbss, unwinds = hdr->size;
  u32 segments = 1 + has[0] + has[1] + has[2] + has[3] + (loader.size || all.find(".interp") ? 1 : 0) + 1 + note_count + threads + unwinds + 2;
  u64 where = sizeof(FileHeader) + segments * sizeof(Segment), in_file = where;
  struct { u64 at, address, size, memory; } loads[4] = {};
  int now = 0;
  u64 relro_end = 0;
  for (Chunk *c : kept) {
    int k = group(c);
    if (k != now) {             // the next kind starts on a page of its own, but goes on in the file
      if (now == 2) relro_end = where = (where + PAGE - 1) & -PAGE, in_file = (in_file + PAGE - 1) & -PAGE;
      else where = ((where + PAGE - 1) & -PAGE) + in_file % PAGE;
      now = k;
      loads[k] = {in_file, where};
    }
    if (c->type == NOBITS && c->flags & TLS) {  // it is made anew for each thread, and takes no room here
      c->address = (where + c->align - 1) & -c->align;
      c->at = in_file;
      continue;
    }
    u64 by = -where & ((c->align ? c->align : 1) - 1);
    where += by;
    if (c->type != NOBITS) in_file += by;
    c->address = where;
    c->at = in_file;
    where += c->size;
    if (c->type != NOBITS) in_file += c->size;
    loads[k].size = in_file - loads[k].at;
    loads[k].memory = where - loads[k].address;
  }
  if (now == 2) relro_end = (where + PAGE - 1) & -PAGE;
  if (threads) {
    u64 align = tdata && tdata->align > (tbss ? tbss->align : 1) ? tdata->align : tbss ? tbss->align : 1;
    thread_start = tdata ? tdata->address : tbss->address;
    thread_end = thread_start + (((tbss ? tbss->address + tbss->size : tdata->address + tdata->size) - thread_start + align - 1) & -align);
  }

  // and all of it
  Bytes out;
  out.fill(in_file);
  for (Chunk *c : kept) {
    if (c->type == NOBITS) continue;
    if (c->flags & EXEC) memset(out.at + c->at, 0xCC, c->size);
    for (Part *p : c->parts) {
      u8 *to = out.at + c->at + p->at;
      if (p->h->type == NOBITS) { memset(to, 0, p->size); continue; }
      memcpy(to, p->data, p->size);
      for (u32 i = 0; i < p->rela_count; i++) apply(p->file, p->name, to + p->rela[i].at, c->address + p->at + p->rela[i].at, p->rela[i], real(p->file->symbols[p->rela[i].symbol]));
    }
  }
  for (Later &l : later) set(got->out.at + l.at, !l.thread ? l.s->type == THREAD ? address(l.s) - thread_start : address(l.s) : address(l.s) - thread_end, 8);
  for (u32 i = 0; i < plt->out.count; i += 8) set(plt->out.at + i + 2, got->address + get(plt->out.at + i + 2, 4) - (plt->address + i + 6), 4);
  for (u32 i = 0; i < late.count; i++) {
    Late &l = late[i];
    u64 v = l.add;
    if (l.to) v += address(l.to) - (l.type == R_TPOFF64 || l.type == R_TLSDESC ? thread_start : 0);
    Rela r = {l.in->address + l.at, l.type, l.name ? l.name->number : 0, i64(v)};
    memcpy(rela->out.at + i * 24, &r, 24);
  }
  auto section_of = [&](const Symbol *s) -> u16 { Chunk *c = s->edge ? s->edge : s->in ? s->in->chunk : nullptr; return c ? c->number ? c->number : 1 : u16(defined(s) ? ABSOLUTE : UNDEFINED); };
  u32 number = 1;
  for (Chunk *c : kept) c->number = number++;
  for (Symbol *s : seen) {
    Sym y = {s->name_at, u8((defined(s) ? s->bind : s->strongly || s->bind != WEAK ? GLOBAL : WEAK) << 4 | s->type), u8(defined(s) ? s->see : 0), section_of(s), address(s), defined(s) ? s->size : 0};
    if (defined(s) && s->type == THREAD) y.value -= thread_start;
    memcpy(dynsym->out.at + s->number * 24, &y, 24);
  }
  for (u32 i = 0; i < entries.count; i++) {
    Entry &e = entries[i];
    set(dynamic->out.at + i * 16, e.tag, 8);
    set(dynamic->out.at + i * 16 + 8, !e.c ? e.v : e.v == 1 ? e.c->size : e.v == 2 ? address((Symbol *)e.c) : e.c->address, 8);
  }
  if (pieces.count) {
    struct Place { u64 function, at; };
    List<Place> places;
    for (Piece *x : pieces) {
      u8 *to = unwind->out.at + x->at;
      u64 a = unwind->address + x->at;
      memcpy(to, x->part->data + x->from, x->size);
      if (x->shared) set(to + 4, x->at + 4 - x->shared->at, 4);
      for (u32 i = 0; i < x->rela_count; i++) apply(x->part->file, ".eh_frame", to + x->rela[i].at - x->from, a + x->rela[i].at - x->from, x->rela[i], real(x->part->file->symbols[x->rela[i].symbol]));
      if (x->shared) places.add({a + 8 + int(get(to + 8, 4)), a});
    }
    sort(places, [](const Place &a, const Place &b) { return a.function < b.function; });
    u8 *h = hdr->out.at;
    set(h, 0x3B031B01, 4);
    set(h + 4, unwind->address - hdr->address - 4, 4);
    set(h + 8, places.count, 4);
    for (u32 i = 0; i < places.count; i++) { set(h + 12 + i * 8, places[i].function - hdr->address, 4); set(h + 16 + i * 8, places[i].at - hdr->address, 4); }
  }
  for (Chunk *c : kept) if (c->out.count) memcpy(out.at + c->at, c->out.at, c->out.count);

  // what is only for those who look: all names, and the list of sections
  Bytes table, names, titles;
  table.fill(24);
  names.add(0);
  titles.add(0);
  auto show = [&](Symbol *s) {
    if (!s->name.size || s->name.starts(".L") || (s->in && s->in->dead) || s->type == SECTION || s->type == FILE_NAME) return;
    table.put(Sym{names.text(s->name), u8(s->bind << 4 | s->type), s->bind ? s->see : u8(0), section_of(s), s->type == THREAD ? address(s) - thread_start : address(s), s->size});
  };
  for (File *f : files) for (u32 i = 1; i < f->sym_count; i++) if (f->sym[i].info >> 4 == LOCAL) show(f->symbols[i]);
  u32 locals = table.count / 24;
  for (Symbol *s : symbols.all) if (defined(s)) show(s);
  List<Header> headers;
  headers.add();
  dynsym->link = dynstr; dynsym->info = 1;
  hash->link = gnu_hash->link = versym->link = rela->link = dynsym;
  verdef->link = verneed->link = dynamic->link = dynstr;
  for (Chunk *c : kept) headers.add({titles.text(c->name), c->type, c->flags, c->address, c->at, c->size, c->link ? c->link->number : 0, c->info, c->align, c->each});
  out.align(8);
  headers.add({titles.text(".symtab"), SYMTAB, 0, 0, out.count, table.count, headers.count + 1, locals, 8, 24});
  out.copy(table.at, table.count);
  headers.add({titles.text(".strtab"), STRTAB, 0, 0, out.count, names.count, 0, 0, 1, 0});
  out.copy(names.at, names.count);
  u32 title = titles.text(".shstrtab");
  headers.add({title, STRTAB, 0, 0, out.count, titles.count, 0, 0, 1, 0});
  out.copy(titles.at, titles.count);
  out.align(8);

  Symbol *start = entry.size ? real(symbols.find(entry)) : nullptr;
  if (start && !defined(start)) fail("nobody has %.*s, to start with", int(entry.size), entry.at);
  FileHeader f = {{0x7F, 'E', 'L', 'F', 2, 1, 1, 3}, 3, 62, 1, start ? address(start) : 0, sizeof(FileHeader), out.count, 0, 64, 56, u16(segments), 64, u16(headers.count), u16(headers.count - 1)};
  out.copy(headers.at, headers.count * sizeof(Header));
  List<Segment> s;
  Segment self = {6, 4, 64, 64, 64, segments * 56, segments * 56, 8};
  s.add(self);
  auto part = [&](u32 type, u32 flags, Chunk *c, u64 align) { s.add({type, flags, c->at, c->address, c->address, c->size, c->size, align}); };
  if (Chunk *c = all.find(".interp"); c && c->size) part(3, 4, c, 1);
  constexpr u32 may[] = {4, 5, 6, 6};
  for (int i = 0; i < 4; i++) {
    if (!has[i]) continue;
    auto &l = loads[i];
    s.add({1, may[i], l.at, l.address, l.address, l.size, l.memory, PAGE});
  }
  u64 front_end = 0;            // the first also holds the headers
  for (Chunk *c : kept) if (!group(c) && c->at + c->size > front_end) front_end = c->at + c->size;
  for (Segment &g : s) if (g.type == 1 && !g.at) g.size = g.memory = front_end;
  part(2, 6, dynamic, 8);
  for (u32 i = 0; i < note_count; i++) part(4, 4, notes[i], notes[i]->align);
  if (threads) {
    u64 align = tdata && (!tbss || tdata->align > tbss->align) ? tdata->align : tbss->align;
    u64 end = tbss ? tbss->address + tbss->size : tdata->address + tdata->size;
    s.add({7, 4, tdata ? tdata->at : tbss->at, thread_start, thread_start, tdata ? tdata->size : 0, end - thread_start, align});
  }
  if (unwinds) part(0x6474E550, 4, hdr, 4);
  s.add({0x6474E551, 6, 0, 0, 0, 0, 0, 16});
  s.add({0x6474E552, 4, loads[2].at, loads[2].address, loads[2].address, loads[2].size, relro_end - loads[2].address, 1});
  if (s.count != segments) fail("%d segments for %d", s.count, segments);
  memcpy(out.at, &f, sizeof f);
  memcpy(out.at + 64, s.at, s.count * 56);
  write_file(argv[1], out.at, out.count, 0755);
}
