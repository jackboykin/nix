// as OUT IN: assembly, as GCC and glibc write it, to an object file. The code is the same,
// byte for byte, as what GNU's assembler makes of it.
#include "base.h"

const char *file, *p;           // where we are reading
int line = 1;

[[noreturn]] void wrong(const char *what) {
  const char *s = p, *e = p;
  while (s[-1] != '\n' && s[-1]) s--;
  while (*e && *e != '\n') e++;
  fail("%s:%d: %s: %.*s", file, line, what, int(e - s), s);
}

// ---- places

struct Section;
struct Symbol;

// What an expression comes to: a symbol, less another, and a number. ref is how it was
// asked for, after an @
struct Value { Symbol *plus, *minus; i64 add; int ref; };

struct Symbol {
  Text name;
  Section *in;                  // nowhere, if it is not from here
  u32 at, item;                 // how far in, and past how many of the things whose size is open
  bool absolute, common, used, seen;
  u8 bind, type, see;
  bool local;                   // said to be
  u64 value, size;
  Value extent;                 // of .size
  Value alias;                  // what it was set to
  u32 index;
};
Table<Symbol> symbols;

// What has no size until all is known: a jump, a gap, a number written short
struct Item {
  enum Kind { JUMP, GAP, ULEB, SLEB, ADVANCE } kind;
  u32 at;                       // before this byte
  int how;                      // the condition; what a gap is made even to
  u32 most;                     // no gap larger than this
  int fill;
  Value v;
  u32 size, past;               // now, and all of them up to here
  bool far;
};

struct Fix { u32 at, item; int type; Value v; u32 size; };

struct Section {
  Text name, title, group;
  bool comdat;
  u32 type;
  u64 flags, each;
  u32 align, number, size;
  Bytes raw;                    // or only counted, when there is nothing in it
  u32 count;
  List<Item> items;
  List<Fix> fixes;
  Bytes out;
  List<Rela> relas;
  Symbol start;
};
Table<Section> sections;
Section *here, *before;
struct Kept { Section *here, *before; };
List<Kept> kept;

void put(u64 v, int n) {
  if (here->type != NOBITS) here->raw.put(v, n);
  else if (v) wrong("nothing can be kept here");
  here->count += n;
}

void fix(int type, Value v, int size) {
  here->fixes.add({here->count, here->items.count, type, v, u32(size)});
  put(0, size);
}

void put_at(Symbol *s) { s->in = here; s->at = here->count; s->item = here->items.count; }
Symbol *now() { Symbol *s = make<Symbol>(); put_at(s); return s; }

Item &item(Item::Kind kind) {
  if (kind != Item::GAP && here->type == NOBITS) wrong("nothing can be kept here");
  Item &i = here->items.add();
  i.kind = kind;
  i.at = here->count;
  return i;
}

void jump(int condition, Value to) { Item &i = item(Item::JUMP); i.how = condition; i.v = to; }

void align(u32 n, int fill = -1, u32 most = 0) {
  if (n & (n - 1)) wrong("not a power of two");
  if (n > here->align) here->align = n;
  if (n < 2) return;
  Item &i = item(Item::GAP);
  i.how = n;
  i.fill = fill;
  i.most = most;
}

// Sections of one name are different ones, if they are of different groups
Section *section(Text name, u32 type = 0, u64 flags = 0, u64 each = 0, Text group = {}) {
  Text full = group.size ? join(name, Text("\0", 1), group) : name;
  Section *s = sections.find(full);
  if (!s) {
    s = &sections[full];
    s->title = name;
    s->group = group;
    auto is = [&](Text t) { return name.starts(t) && (name.size == t.size || name[t.size] == '.' || t[t.size - 1] == '.'); };
    if (!type) {
      if (is(".text") || is(".init") || is(".fini")) flags = ALLOC | EXEC;
      else if (is(".data") || is(".bss") || is(".init_array") || is(".fini_array") || is(".ctors") || is(".dtors")) flags = ALLOC | WRITE;
      else if (is(".tdata") || is(".tbss")) flags = ALLOC | WRITE | TLS;
      else if (is(".rodata") || is(".eh_frame")) flags = ALLOC;
      type = is(".bss") || is(".tbss") ? NOBITS : is(".note") ? NOTE : PROGBITS;
    }
    if (is(".init_array")) type = INIT_ARRAY;
    if (is(".fini_array")) type = FINI_ARRAY;
    if (is(".preinit_array")) type = PREINIT_ARRAY;
    s->type = type;
    s->flags = flags | (group.size ? IN_GROUP : 0);
    s->each = each;
    s->align = 1;
    s->start.in = s;
    s->start.name = name;
    s->start.type = SECTION;
  }
  return s;
}
void enter(Section *s) { before = here; here = s; }

// ---- reading

char kinds[256];                // 1 starts a name, 2 is a digit
void blanks() { while (*p == ' ' || *p == '\t') p++; }
bool at_end() { blanks(); return *p == '\n' || !*p || *p == '#' || *p == ';'; }
bool eat(char c) { blanks(); if (*p != c) return false; p++; return true; }
void expect(char c) { if (!eat(c)) wrong("something else was expected"); }

Bytes quoted() {
  Bytes b;
  expect('"');
  while (*p != '"') {
    int c = *p++;
    if (!c || c == '\n') wrong("a string is not closed");
    if (c == '\\') {
      c = *p++;
      if (c >= '0' && c <= '7') {
        c -= '0';
        for (int n = 1; n < 3 && *p >= '0' && *p <= '7'; n++) c = c * 8 + *p++ - '0';
      } else c = c == 'n' ? 10 : c == 't' ? 9 : c == 'r' ? 13 : c == 'b' ? 8 : c == 'f' ? 12 : c;
    }
    b.add(c);
  }
  p++;
  return b;
}

Text name() {
  blanks();
  if (*p == '"') { Bytes b = quoted(); return {(char *)b.at, b.count}; }
  const char *s = p;
  while (kinds[u8(*p)]) p++;
  if (p == s) wrong("a name was expected");
  return {s, u64(p - s)};
}
Symbol *symbol() { Symbol *s = &symbols[name()]; s->seen = true; return s; }

// 1: is a place that may be there many times; 1b is the last of them, 1f the next
struct Numbered { Text name; Symbol *last, *next; };
Table<Numbered> numbered;

constexpr struct { Text name; int type; } refs[] = {
  {"PLT", R_PLT32}, {"GOTPCREL", R_GOTPCREL}, {"GOTTPOFF", R_GOTTPOFF}, {"TPOFF", R_TPOFF32}, {"DTPOFF", R_DTPOFF32}, {"TLSGD", R_TLSGD}, {"TLSLD", R_TLSLD},
  {"TLSDESC", R_GOTPC32_TLSDESC}, {"TLSCALL", R_TLSDESC_CALL}, {"SIZE", R_SIZE32}, {"GOTOFF", R_GOTOFF64}};

Value expression(int level = 0);

Value primary() {
  blanks();
  char c = *p;
  if (c == '(') { p++; Value v = expression(); expect(')'); return v; }
  if (c == '+') { p++; return primary(); }
  if (c == '-') { p++; Value v = primary(); return {v.minus, v.plus, -v.add, v.ref}; }
  if (c == '~' || c == '!') { p++; Value v = primary(); if (v.plus || v.minus) wrong("a number was expected"); return {0, 0, c == '~' ? ~v.add : !v.add, 0}; }
  if (c == '\'') { p += 2; if (*p == '\'') p++; return {0, 0, p[-1] == '\'' ? p[-2] : p[-1], 0}; }
  if (kinds[u8(c)] == 2) {
    const char *s = p;
    while (kinds[u8(*s)] == 2) s++;
    if ((*s == 'f' || *s == 'b') && !kinds[u8(s[1])]) {
      Numbered &l = numbered[{p, u64(s - p)}];
      p = s + 1;
      if (*s == 'f' && !l.next) l.next = make<Symbol>();
      if (*s == 'b' && !l.last) wrong("there is none before");
      return {*s == 'f' ? l.next : l.last, 0, 0, 0};
    }
    char *end;
    u64 v = strtoull(p, &end, 0);
    for (p = end; *p == 'U' || *p == 'L' || *p == 'u' || *p == 'l';) p++;
    return {0, 0, i64(v), 0};
  }
  if (c == '.' && !kinds[u8(p[1])]) { p++; return {now(), 0, 0, 0}; }
  Symbol *s = symbol();
  if (s->absolute) return {0, 0, i64(s->value), 0};
  Value v = {s, 0, 0, 0};
  if (*p == '@') {
    p++;
    Text t = name();
    for (auto &r : refs) if (r.name.size == t.size && !strncasecmp(r.name.at, t.at, t.size)) v.ref = r.type;
    if (!v.ref) wrong("no such way to ask for it");
    if (v.ref == R_GOTTPOFF || v.ref == R_TPOFF32 || v.ref == R_DTPOFF32 || v.ref == R_TLSGD || v.ref == R_TLSLD) s->type = THREAD;
  }
  return v;
}

Value expression(int level) {   // * and shifts go first, then the bits, then + and -
  constexpr struct { const char *s; int level; } operators[] = {{"<<", 3}, {">>", 3}, {"==", 1}, {"!=", 1}, {"<=", 1}, {">=", 1}, {"&&", 0}, {"||", 0}, {"<", 1}, {">", 1}, {"*", 3}, {"/", 3}, {"%", 3}, {"|", 2}, {"&", 2}, {"^", 2}, {"+", 1}, {"-", 1}};
  Value a = level < 3 ? expression(level + 1) : primary();
  for (;;) {
    blanks();
    const char *found = nullptr;
    for (auto &o : operators)
      if (*p == o.s[0] && (!o.s[1] || p[1] == o.s[1])) { if (o.level == level) found = o.s; break; }
    if (!found) return a;
    p += strlen(found);
    Value b = level < 3 ? expression(level + 1) : primary();
    if (*found == '-') { Symbol *t = b.plus; b = {b.minus, t, -b.add, b.ref}; }
    if (*found == '+' || *found == '-') {
      if (a.plus && a.plus == b.minus) a.plus = b.minus = nullptr;
      if (a.minus && a.minus == b.plus) a.minus = b.plus = nullptr;
      if ((a.plus && b.plus) || (a.minus && b.minus)) wrong("too many symbols");
      a = {a.plus ? a.plus : b.plus, a.minus ? a.minus : b.minus, a.add + b.add, a.ref | b.ref};
      continue;
    }
    if (a.plus || a.minus || b.plus || b.minus) wrong("only numbers can do that");
    i64 x = a.add, y = b.add;
    if ((*found == '/' || *found == '%') && !y) wrong("divided by zero");
    char c = *found, d = found[1];
    a.add = c == '*' ? x * y : c == '/' ? x / y : c == '%' ? x % y : c == '^' ? x ^ y : c == '<' && d == '<' ? i64(u64(x) << y) : c == '>' && d == '>' ? i64(u64(x) >> y)
      : c == '|' ? d ? x || y : x | y : c == '&' ? d ? x && y : x & y : c == '=' ? -(x == y) : c == '!' ? -(x != y) : c == '<' ? -(d ? x <= y : x < y) : -(d ? x >= y : x > y);
  }
}

i64 number() {
  Value v = expression();
  if (v.plus && v.minus && v.plus->in && v.plus->in == v.minus->in && v.plus->item == v.minus->item) return i64(v.plus->at) - v.minus->at + v.add;
  if (v.plus || v.minus) wrong("a number was expected");
  return v.add;
}

#include "x86.h"

Register &register_name() {
  expect('%');
  Register *r = registers.find(name());
  if (!r) wrong("no such register");
  return *r;
}

void operand() {
  if (count == 6) wrong("too many operands");
  Operand &a = o[count++];
  a = {};
  a.index = -1;
  if (eat('*')) a.star = true;
  blanks();
  auto extras = [&] {           // {%k1} {z} {1to8}
    while (eat('{')) {
      blanks();
      if (*p == '%') a.mask = register_name().number;
      else if (*p == 'z') { p++; a.zero = true; }
      else if (*p == '1') { a.spread = true; while (*p && *p != '}') p++; }
      else wrong("not after an operand");
      expect('}');
    }
  };
  if (*p == '$') { p++; a.kind = Operand::IMMEDIATE; a.v = expression(); return; }
  if (*p == '%') {
    Register &r = register_name();
    if (r.size == SEGMENT && eat(':')) { constexpr u8 prefix[] = {0x26, 0x2E, 0x36, 0x3E, 0x64, 0x65}; a.segment = prefix[r.number]; blanks(); }
    else {
      a.kind = Operand::REGISTER;
      a.size = r.size;
      a.number = r.number;
      if (r.size == FLOAT && eat('(')) { a.number = number(); expect(')'); }
      return extras();
    }
  }
  a.kind = Operand::MEMORY;
  a.number = -1;
  auto based = [] { const char *s = p; if (*s != '(') return false; do s++; while (*s == ' ' || *s == '\t'); return *s == '%' || *s == ','; };
  if (!based()) a.v = expression();
  blanks();
  if (based()) {
    p++;
    blanks();
    if (*p == '%') {
      Register &r = register_name();
      a.number = r.size == RIP ? -2 : r.number;
      a.narrow = r.size == LONG;
    }
    if (eat(',')) {
      blanks();
      if (*p == '%') { Register &r = register_name(); a.index = r.number; a.narrow |= r.size == LONG; }
      if (eat(',')) for (int n = number(); n > 1; n /= 2) a.scale++;
    }
    expect(')');
  }
  extras();
}

// ---- how to undo what a function did to the stack, as DWARF has it

enum { ADVANCE_LOC = 0x40, OFFSET = 0x80, RESTORE = 0xC0, UNDEFINED_REG = 7, SAME_VALUE, REGISTER_IN, REMEMBER, RESTORE_STATE, DEF_CFA, DEF_CFA_REGISTER, DEF_CFA_OFFSET, ESCAPE = 256 };
struct Undo { int what; int r; i64 n; Symbol *from, *to; Bytes raw; };
struct Function {
  Section *in;
  Symbol *start, *end, *last;
  i64 offset;
  List<i64> offsets;
  int personality_how, lsda_how;
  Value personality, lsda;
  bool simple, signal;
  List<Undo> undo;
};
List<Function *> functions;
Function *f;

int dwarf_register() {
  blanks();
  if (kinds[u8(*p)] == 2) return number();
  if (*p == '%') p++;
  Text n = name();
  Register *r = registers.find(n);
  if (!r) wrong("no such register");
  constexpr int numbers[] = {0, 2, 1, 3, 7, 6, 4, 5};
  if (r->size == RIP) return 16;
  if (r->size == XMM) return 17 + r->number;
  return r->number < 8 ? numbers[r->number] : r->number;
}

void undo(int what, int r = 0, i64 n = 0) {
  if (here->count != f->last->at || here->items.count != f->last->item || here != f->last->in) {
    Symbol *s = now();
    f->undo.add({ADVANCE_LOC, 0, 0, f->last, s});
    f->last = s;
  }
  f->undo.add({what, r, n});
}

void cfi(Text d) {
  if (d == "sections") { while (!at_end()) p++; return; }
  if (d == "startproc") {
    if (f) wrong("the last function has no end");
    f = make<Function>();
    f->in = here;
    f->start = f->last = now();
    f->offset = 8;
    f->personality_how = f->lsda_how = 255;
    if (!at_end()) f->simple = name() == "simple";
    functions.add(f);
    return;
  }
  if (!f) wrong("not in a function");
  if (d == "endproc") { f->end = now(); f = nullptr; return; }
  if (d == "personality" || d == "lsda") {
    int how = number();
    Value v = {};
    if (how != 255) { expect(','); v = expression(); }
    if (d == "lsda") f->lsda = v, f->lsda_how = how; else f->personality = v, f->personality_how = how;
    return;
  }
  if (d == "signal_frame") { f->signal = true; return; }
  if (d == "remember_state") { f->offsets.add(f->offset); return undo(REMEMBER); }
  if (d == "restore_state") { if (!f->offsets.count) wrong("nothing was remembered"); f->offset = f->offsets[--f->offsets.count]; return undo(RESTORE_STATE); }
  if (d == "def_cfa_offset") return undo(DEF_CFA_OFFSET, 0, f->offset = number());
  if (d == "adjust_cfa_offset") return undo(DEF_CFA_OFFSET, 0, f->offset += number());
  if (d == "escape") {
    undo(ESCAPE);
    do {
      Value v = expression();
      if (v.plus || v.minus) wrong("a number was expected");
      f->undo.last().raw.add(v.add);
    } while (eat(','));
    return;
  }
  int r = dwarf_register();
  auto second = [] { expect(','); return number(); };
  if (d == "def_cfa") { f->offset = second(); return undo(DEF_CFA, r, f->offset); }
  if (d == "def_cfa_register") return undo(DEF_CFA_REGISTER, r);
  if (d == "offset") return undo(OFFSET, r, second());
  if (d == "rel_offset") return undo(OFFSET, r, second() - f->offset);
  if (d == "register") { expect(','); return undo(REGISTER_IN, r, dwarf_register()); }
  if (d == "restore" || d == "undefined" || d == "same_value")
    for (;; r = dwarf_register()) { undo(d[0] == 'r' ? RESTORE : d[0] == 'u' ? UNDEFINED_REG : SAME_VALUE, r); if (!eat(',')) return; }
  wrong("no such thing to undo");
}

void put_uleb(u64 v) { u8 b[10]; for (u32 i = 0, n = uleb(b, v); i < n; i++) put(b[i], 1); }
void put_sleb(i64 v) { u8 b[10]; for (u32 i = 0, n = sleb(b, v); i < n; i++) put(b[i], 1); }

void put_undo(const Undo &u) {
  if (u.what == ESCAPE) { for (u8 b : u.raw) put(b, 1); return; }
  if (u.what == ADVANCE_LOC) { item(Item::ADVANCE).v = {u.to, u.from, 0, 0}; return; }
  if (u.what == OFFSET) {
    i64 n = u.n / -8;
    if (n < 0) { put(0x11, 1); put_uleb(u.r); return put_sleb(n); }
    put(u.r < 64 ? OFFSET | u.r : 5, 1);
    if (u.r > 63) put_uleb(u.r);
    return put_uleb(n);
  }
  if (u.what == RESTORE) { put(u.r < 64 ? RESTORE | u.r : 6, 1); if (u.r > 63) put_uleb(u.r); return; }
  put(u.what, 1);
  if (u.what == REMEMBER || u.what == RESTORE_STATE) return;
  if (u.what != DEF_CFA_OFFSET) put_uleb(u.r);
  if (u.what == DEF_CFA || u.what == DEF_CFA_OFFSET || u.what == REGISTER_IN) put_uleb(u.n);
}

// Functions that start alike share what they start with
struct Shared { Function *f; u32 same; Symbol *at; };
List<Shared> shared;

void put_pointer(int how, Value v) { fix(how & 0x10 ? R_PC32 : (how & 15) == 0 ? R_64 : R_32, v, (how & 15) == 0 || (how & 15) == 12 ? 8 : 4); }

void put_functions() {
  if (f) wrong("the last function has no end");
  if (!functions.count) return;
  enter(section(".eh_frame"));
  auto starting = [](const Undo &u) { return u.what != ADVANCE_LOC && u.what != REMEMBER && u.what != ESCAPE; };
  for (Function *f : functions) {
    Shared *s = nullptr;
    for (Shared &c : shared) {
      Function *g = c.f;
      if (g->signal != f->signal || g->simple != f->simple || g->personality_how != f->personality_how || g->lsda_how != f->lsda_how || g->personality.plus != f->personality.plus) continue;
      u32 i = 0;
      while (i < c.same && i < f->undo.count && g->undo[i].what == f->undo[i].what && g->undo[i].r == f->undo[i].r && g->undo[i].n == f->undo[i].n) i++;
      if (i == c.same) { s = &c; break; }
    }
    if (!s) {
      s = &shared.add();
      s->f = f;
      while (s->same < f->undo.count && starting(f->undo[s->same])) s->same++;
      Symbol *start = make<Symbol>(), *end = make<Symbol>();
      s->at = now();
      fix(0, {end, start}, 4);
      put_at(start);
      put(0, 4);
      put(1, 1);
      bool p = f->personality_how != 255, l = f->lsda_how != 255;
      put('z', 1);
      if (p) put('P', 1);
      if (l) put('L', 1);
      put('R', 1);
      if (f->signal) put('S', 1);
      put(0, 1);
      put_uleb(1);
      put_sleb(-8);
      put(16, 1);
      int size = (f->personality_how & 15) == 0 || (f->personality_how & 15) == 12 ? 8 : 4;
      put_uleb(1 + (p ? 1 + size : 0) + l);
      if (p) { put(f->personality_how, 1); put_pointer(f->personality_how, f->personality); }
      if (l) put(f->lsda_how, 1);
      put(0x1B, 1);
      if (!f->simple) { put_undo({DEF_CFA, 7, 8}); put_undo({OFFSET, 16, -8}); }
      for (u32 i = 0; i < s->same; i++) put_undo(f->undo[i]);
      align(4, 0);
      put_at(end);
    }
    Symbol *start = make<Symbol>(), *end = make<Symbol>();
    fix(0, {end, start}, 4);
    put_at(start);
    fix(0, {start, s->at}, 4);
    fix(R_PC32, {f->start}, 4);
    fix(0, {f->end, f->start}, 4);
    put_uleb(f->lsda_how == 255 ? 0 : (f->lsda_how & 15) == 0 || (f->lsda_how & 15) == 12 ? 8 : 4);
    if (f->lsda_how != 255) put_pointer(f->lsda_how, f->lsda);
    for (u32 i = s->same; i < f->undo.count; i++) put_undo(f->undo[i]);
    align(f == functions.last() ? 8 : 4, 0);
    put_at(end);
  }
}

// ---- directives

struct Version { Symbol *of; Text as; };
List<Version> versions;

void read_section() {
  Text n;
  blanks();
  if (*p == '"') n = name();
  else { const char *s = p; while (*p > ' ' && *p != ',' && *p != ';') p++; n = {s, u64(p - s)}; }
  if (!eat(',')) { if (!at_end()) number(); return enter(section(n)); }
  u64 flags = 0, each = 0;
  bool link = false, same_group = false;
  Text group = {};
  for (u8 c : quoted())
    switch (c) {
    case 'a': flags |= ALLOC; break;
    case 'w': flags |= WRITE; break;
    case 'x': flags |= EXEC; break;
    case 'M': flags |= MERGE; break;
    case 'S': flags |= STRINGS; break;
    case 'T': flags |= TLS; break;
    case 'G': link = true; break;
    case '?': same_group = true; break;
    case 'R': flags |= RETAIN; break;
    case 'e': flags |= EXCLUDE; break;
    default: wrong("no such kind of section");
    }
  u32 type = n.starts(".note") && !(n == ".note.GNU-stack") ? NOTE : PROGBITS;
  if (eat(',')) {
    blanks();
    if (*p == '@' || *p == '%') {
      p++;
      Text t = name();
      type = t == "nobits" ? NOBITS : t == "note" ? NOTE : t == "init_array" ? INIT_ARRAY : t == "fini_array" ? FINI_ARRAY : t == "preinit_array" ? PREINIT_ARRAY : PROGBITS;
      eat(',');
    }
    if (flags & MERGE) { each = number(); eat(','); }
    if (link) { group = name(); if (eat(',')) name(); }
  }
  if (same_group) group = here->group;
  enter(section(n, type, flags, each, group));
}

void values(int size) {
  if (at_end()) return;
  do {
    Value v = expression();
    if (!v.plus && !v.minus) { put(v.add, size); continue; }
    int type = v.minus ? 0 : v.ref == R_TPOFF32 && size == 8 ? R_TPOFF64 : v.ref == R_DTPOFF32 && size == 8 ? R_DTPOFF64 : v.ref == R_SIZE32 && size == 8 ? R_SIZE64
      : v.ref ? v.ref : size == 8 ? R_64 : size == 4 ? R_32 : size == 2 ? R_16 : R_8;
    fix(type, v, size);
  } while (eat(','));
}

void set_to(Symbol *s, Value v) {
  if (!v.plus && !v.minus) { s->absolute = true; s->value = v.add; return; }
  if (v.minus) {
    if (v.plus && v.plus->in && v.plus->in == v.minus->in && v.plus->item == v.minus->item) { s->absolute = true; s->value = v.plus->at - v.minus->at + v.add; return; }
    wrong("too much to ask");
  }
  s->alias = v;
}

void directive(Text d) {
  if (d.starts(".cfi_")) return cfi(d.from(5));
  if (d == ".byte") return values(1);
  if (d == ".value" || d == ".short" || d == ".word" || d == ".hword" || d == ".2byte") return values(2);
  if (d == ".long" || d == ".int" || d == ".4byte") return values(4);
  if (d == ".quad" || d == ".8byte") return values(8);
  if (d == ".text" || d == ".data" || d == ".bss") { enter(section(d)); if (!at_end()) wrong("no such part of it"); return; }
  if (d == ".section") return read_section();
  if (d == ".pushsection") { kept.add({here, before}); return read_section(); }
  if (d == ".popsection") { if (!kept.count) wrong("nothing was put away"); Kept k = kept[--kept.count]; here = k.here; before = k.before; return; }
  if (d == ".previous") { Section *s = here; here = before; before = s; return; }
  if (d == ".ascii" || d == ".string" || d == ".asciz") {
    if (at_end()) return;
    do { for (u8 c : quoted()) put(c, 1); if (d.size != 6 || d[1] != 'a' || d[5] != 'i') put(0, 1); } while (eat(','));
    return;
  }
  if (d == ".base64") {
    do {
      u32 v = 0, n = 0;
      for (u8 c : quoted()) {
        if (c == '=') break;
        v = v << 6 | (c >= 'a' ? c - 'a' + 26 : c >= 'A' ? c - 'A' : c >= '0' ? c - '0' + 52 : c == '+' ? 62 : 63);
        if (int k = n++ % 4) put(v >> (6 - 2 * k) & 255, 1);
      }
    } while (eat(','));
    return;
  }
  if (d == ".zero" || d == ".skip" || d == ".space") { u32 n = number(); int c = eat(',') ? number() : 0; if (here->type == NOBITS) here->count += n; else while (n--) put(c, 1); return; }
  if (d == ".fill") { u32 n = number(); int s = eat(',') ? number() : 1; u64 v = eat(',') ? number() : 0; while (n--) put(v, s); return; }
  if (d == ".align" || d == ".balign" || d == ".p2align") {
    u32 n = number();
    int fill = -1;
    u32 most = 0;
    if (eat(',')) { blanks(); if (*p != ',' && !at_end()) fill = number(); if (eat(',')) most = number(); }
    return align(d == ".p2align" ? 1u << n : n, fill, most);
  }
  if (d == ".uleb128" || d == ".sleb128") {
    bool s = d[1] == 's';
    do {
      Value v = expression();
      if (v.plus || v.minus) item(s ? Item::SLEB : Item::ULEB).v = v;
      else if (s) put_sleb(v.add);
      else put_uleb(v.add);
    } while (eat(','));
    return;
  }
  if (d == ".double" || d == ".float") {
    do { blanks(); char *end; double v = strtod(p, &end); float w = v; u64 u = 0; if (d[1] == 'd') memcpy(&u, &v, 8); else memcpy(&u, &w, 4); p = end; put(u, d[1] == 'd' ? 8 : 4); } while (eat(','));
    return;
  }
  auto each = [](auto what) { do what(symbol()); while (eat(',')); };
  if (d == ".globl" || d == ".global") return each([](Symbol *s) { if (s->bind != WEAK) s->bind = GLOBAL; });
  if (d == ".weak") return each([](Symbol *s) { s->bind = WEAK; });
  if (d == ".local") return each([](Symbol *s) { s->local = true; });
  if (d == ".hidden") return each([](Symbol *s) { s->see = HIDDEN; });
  if (d == ".internal") return each([](Symbol *s) { s->see = INTERNAL; });
  if (d == ".protected") return each([](Symbol *s) { s->see = PROTECTED; });
  if (d == ".type") {
    Symbol *s = symbol();
    eat(',');
    blanks();
    if (*p == '@' || *p == '%') p++;
    Text t = name();
    s->type = t == "function" || t == "STT_FUNC" ? FUNC : t == "object" ? OBJECT : t == "gnu_indirect_function" ? IFUNC : t == "tls_object" ? THREAD : t == "gnu_unique_object" ? OBJECT : t == "notype" ? NOTYPE : (wrong("no such type"), 0);
    if (t == "gnu_unique_object") s->bind = UNIQUE;
    return;
  }
  if (d == ".size") { Symbol *s = symbol(); expect(','); s->extent = expression(); return; }
  if (d == ".comm" || d == ".lcomm") {
    Symbol *s = symbol();
    expect(',');
    u64 size = number(), even = eat(',') ? number() : size >= 32 ? 32 : 8;
    s->size = size;
    if (!s->type) s->type = OBJECT;
    if (s->local || d[1] == 'l') {
      Section *was = here, *then = before;
      here = section(".bss");
      align(even);
      put_at(s);
      here->count += size;
      here = was;
      before = then;
      return;
    }
    s->common = true;
    s->value = even;
    if (!s->bind) s->bind = GLOBAL;
    return;
  }
  if (d == ".set" || d == ".equ") { Symbol *s = symbol(); expect(','); return set_to(s, expression()); }
  if (d == ".weakref") { Symbol *s = symbol(); expect(','); Symbol *t = symbol(); s->alias = {t}; if (!t->bind) t->bind = WEAK; return; }
  if (d == ".symver") {
    Symbol *s = symbol();
    expect(',');
    blanks();
    const char *b = p;
    while (kinds[u8(*p)] || *p == '@') p++;
    versions.add({s, {b, u64(p - b)}});
    while (!at_end()) p++;
    return;
  }
  if (d == ".file" || d == ".loc" || d == ".ident") { while (*p && *p != '\n') p++; return; }
  wrong("no such directive");
}

void read_all() {
  while (*p) {
    if (at_end()) {
      if (*p == ';') { p++; continue; }
      while (*p && *p != '\n') p++;
      if (*p) p++, line++;
      pending.count = 0;
      continue;
    }
    const char *start = p;
    if (kinds[u8(*p)] == 2) {   // a numbered place
      while (kinds[u8(*p)] == 2) p++;
      Numbered &l = numbered[{start, u64(p - start)}];
      expect(':');
      l.last = l.next ? l.next : make<Symbol>();
      l.next = nullptr;
      put_at(l.last);
      continue;
    }
    Text n = name();
    if (*p == ':') {
      p++;
      Symbol &s = symbols[n];
      if (s.in || s.absolute || s.common) wrong("it is somewhere already");
      s.seen = true;
      put_at(&s);
      continue;
    }
    if (*start == '.') { directive(n); if (!at_end()) wrong("more than was expected"); continue; }
    blanks();
    if (*p == '=' && p[1] != '=') { p++; set_to(&symbols[n], expression()); continue; }
    char lower[32] = {};
    if (n.size > 30) wrong("no such instruction");
    for (u32 i = 0; i < n.size; i++) lower[i] = n.at[i] >= 'A' && n.at[i] <= 'Z' ? n.at[i] + 32 : n.at[i];
    n = {lower, n.size};
    if (Row *r = rows.find(n); r && r->kind == PREFIX) {
      if (at_end()) byte(r->a); else pending.add(r->a);
      continue;
    }
    count = 0;
    if (!at_end()) do operand(); while (eat(','));
    if (!at_end()) wrong("more than was expected");
    instruction(n);
    pending.count = 0;
  }
}

// ---- how large everything is, once all has been read

Value real(Symbol *s, i64 add = 0) {    // what a name was set to
  for (int i = 0; s->alias.plus; i++) { add += s->alias.add; s = s->alias.plus; if (i > 100) fail("%s: it is set to itself", file); }
  return {s, 0, add, 0};
}
u32 address(const Symbol *s) { return s->at + (s->item ? s->in->items[s->item - 1].past : 0); }
i64 between(const Value &v) {
  Value a = real(v.plus), b = real(v.minus);
  if (!a.plus->in || a.plus->in != b.plus->in) fail("%s: %.*s and %.*s are not in the same section", file, int(a.plus->name.size), a.plus->name.at, int(b.plus->name.size), b.plus->name.at);
  return i64(address(a.plus)) + a.add - address(b.plus) - b.add + v.add;
}
int type_of(Symbol *s) {        // one that is chosen when the program starts says so wherever it is named
  int type = s->type;
  for (; s; s = s->alias.plus) if (s->type == IFUNC || !type) type = s->type;
  return type;
}
// Whether where it is, seen from this section, is for us to say
bool ours(const Section *s, Symbol *t, bool jump = false) {
  return real(t).plus->in == s && (!t->bind || (jump && t->bind == GLOBAL && t->see)) && type_of(t) != IFUNC;
}

// Jumps start short and only ever grow. The first time round they stay as they are, for the
// gaps to find their size
void lay_out() {
  for (int round = 0, moved = true; moved; round++) {
    moved = !round;
    for (Section *s : sections.all) {
      u32 past = 0;
      for (Item &i : s->items) {
        u32 at = i.at + past, size = i.size;
        switch (i.kind) {
        case Item::JUMP:
          if (!i.far) {
            if (!i.v.plus || !ours(s, i.v.plus, true)) i.far = true;
            else if (round) {
              Value t = real(i.v.plus, i.v.add);
              i64 by = i64(address(t.plus)) + t.add - (at + 2);
              int moves = past + i.size - i.past;       // what is still ahead moves with us, but for what the gaps take up
              for (Item *g = &i + 1; moves && g < s->items.at + t.plus->item; g++)
                if (g->kind == Item::GAP) moves = moves < 0 ? -(-moves & -g->how) : moves & -g->how;
              if (t.plus->item > u32(&i - s->items.at)) by += moves;
              i.far = by < -128 || by > 127;
            }
          }
          size = i.far ? i.how < 0 ? 5 : 6 : 2;
          break;
        case Item::GAP: size = -at & (i.how - 1); if (i.most && size > i.most) size = 0; break;
        case Item::ULEB: { u8 b[10]; size = uleb(b, between(i.v)); if (size < i.size) size = i.size; break; }
        case Item::SLEB: { u8 b[10]; size = sleb(b, between(i.v)); if (size < i.size) size = i.size; break; }
        case Item::ADVANCE: { i64 n = between(i.v); size = !n ? 0 : n < 64 ? 1 : n < 256 ? 2 : n < 65536 ? 3 : 5; break; }
        }
        past += size;
        if (size != i.size || past != i.past) moved = true;
        i.size = size;
        i.past = past;
      }
      s->size = s->count + past;
    }
  }
}

void gap(Bytes &b, const Item &i, bool code) {
  constexpr const char *nops[] = {"\x90", "\x66\x90", "\x0F\x1F\x00", "\x0F\x1F\x40\x00", "\x0F\x1F\x44\x00\x00", "\x66\x0F\x1F\x44\x00\x00", "\x0F\x1F\x80\x00\x00\x00\x00",
    "\x0F\x1F\x84\x00\x00\x00\x00\x00", "\x66\x0F\x1F\x84\x00\x00\x00\x00\x00", "\x66\x2E\x0F\x1F\x84\x00\x00\x00\x00\x00", "\x66\x66\x2E\x0F\x1F\x84\x00\x00\x00\x00\x00"};
  if (!code || i.fill >= 0) { for (u32 n = i.size; n--;) b.add(i.fill > 0 ? i.fill : 0); return; }
  if (u32 k = i.size % 11) b.copy(nops[k - 1], k);
  for (u32 n = i.size / 11; n--;) b.copy(nops[10], 11);
}

List<Symbol *> wanted;

void fill_in(Section *s) {
  if (s->type == NOBITS) return;
  Bytes &b = s->out;
  b.grow(s->size);
  u32 from = 0;
  bool code = s->flags & EXEC;
  auto want = [&](u64 at, int type, Value v) {
    Value r = real(v.plus);
    if (!r.plus->in && !r.plus->common) { v.plus = r.plus; v.add += r.add; }
    v.plus->used = true;
    s->relas.add({at, u32(type), wanted.count, v.add});
    wanted.add(v.plus);
  };
  for (Item &i : s->items) {
    b.copy(s->raw.at + from, i.at - from);
    from = i.at;
    u32 at = b.count;
    switch (i.kind) {
    case Item::JUMP: {
      if (!i.far) { b.put(i.how < 0 ? 0xEB : 0x70 + i.how, 1); }
      else if (i.how < 0) b.put(0xE9, 1);
      else b.put(0x800F | i.how << 8, 2);
      u32 end = at + i.size, n = end - b.count;
      if (i.v.plus && ours(s, i.v.plus, true)) { Value t = real(i.v.plus, i.v.add); b.put(address(t.plus) + t.add - end, n); break; }
      if (!i.v.plus) fail("%s: a jump to a number", file);
      Value v = i.v;
      v.add -= 4;
      want(b.count, v.ref ? v.ref : v.plus->bind || !real(v.plus).plus->in ? R_PLT32 : R_PC32, v);
      b.put(0, 4);
      break;
    }
    case Item::GAP: gap(b, i, code); break;
    case Item::ULEB: { u8 t[10]; b.copy(t, uleb(t, between(i.v))); break; }
    case Item::SLEB: { u8 t[10]; b.copy(t, sleb(t, between(i.v))); break; }
    case Item::ADVANCE: {
      u64 n = between(i.v);
      if (i.size == 1) b.put(0x40 | n, 1);
      else if (i.size) { b.put(i.size == 2 ? 2 : i.size == 3 ? 3 : 4, 1); b.put(n, i.size - 1); }
    }
    }
    if (b.count != at + i.size) fail("%s: a size is not what it was", file);
  }
  b.copy(s->raw.at + from, s->raw.count - from);

  for (Fix &x : s->fixes) {
    u32 at = x.at + (x.item ? s->items[x.item - 1].past : 0);
    Value v = x.v;
    int type = x.type;
    if (!type || v.minus) {     // the distance between two
      if (!v.plus) fail("%s: less a symbol", file);
      Value a = real(v.plus), c = real(v.minus);
      if (a.plus->in && a.plus->in == c.plus->in) { set(b.at + at, between(v), x.size); continue; }
      if (c.plus->in != s) fail("%s: %.*s is in another section", file, int(c.plus->name.size), c.plus->name.at);
      v.add += i64(at) - address(c.plus) - c.add;
      v.minus = nullptr;
      type = x.size == 8 ? R_PC64 : x.size == 4 ? R_PC32 : x.size == 2 ? R_PC16 : R_PC8;
    }
    bool near = type == R_PC32 || type == R_PC8 || type == R_PLT32 || type == R_PC64;
    if (near && ours(s, v.plus)) {
      Value t = real(v.plus, v.add);
      i64 by = i64(address(t.plus)) + t.add - at;
      if (type == R_PC8 && (by < -128 || by > 127)) fail("%s: too far for a short jump", file);
      set(b.at + at, by, x.size);
      continue;
    }
    if (type == R_PLT32 && !v.plus->bind && real(v.plus).plus->in) type = R_PC32;
    want(at, type, v);
  }
}

// ---- the file: header, sections, symbols, names, what is wanted, the list of sections

void write_out(const char *name) {
  List<Section *> all = sections.all;
  u32 groups = 0;
  Table<Symbol> grouped;
  List<Symbol *> group;
  for (Section *s : all) if (s->group.size && !grouped.find(s->group)) group.add(&grouped[s->group]);
  groups = group.count;
  u32 n = 1 + groups;
  for (Section *s : all) s->number = n++;

  Bytes out, names, titles, table;
  names.add(0);
  titles.add(0);
  List<Header> headers;
  headers.add();
  u32 number = 1;
  table.fill(sizeof(Sym));
  auto emit = [&](Symbol *s) {
    Value r = real(s);
    Symbol *t = r.plus;
    Sym y = {names.text(s->name), u8(s->bind << 4 | type_of(s)), u8(s->see), UNDEFINED, 0, s->size ? s->size : t->size};
    if (t->absolute) y.section = ABSOLUTE, y.value = t->value + r.add;
    else if (t->common) y.section = IN_COMMON, y.value = t->value;
    else if (t->in) {
      y.section = t->in->number;
      y.value = address(t) + r.add;
      if (t->in->flags & TLS) y.info = s->bind << 4 | THREAD;
    }
    table.put(y);
    s->index = number++;
  };
  auto extent = [&](Symbol *s) {
    Value v = s->extent;
    if (v.plus) s->size = between(v);
    else if (v.add) s->size = v.add;
  };
  for (u32 i = 0; i < symbols.all.count; i++) extent(symbols.all[i]);

  for (Version &v : versions) {         // foo, foo@V: one more name for it, or only another
    Symbol *t = real(v.of).plus;
    if (t->in || t->absolute || t->common) {
      Symbol &a = symbols[v.as];
      u32 at = v.as.find('@');
      if (v.as.from(at).starts("@@@")) { a.name = join(v.as.upto(at), v.as.from(at + 1)); }
      a.alias = {v.of};
      a.bind = v.of->bind;
      a.type = v.of->type;
      a.see = v.of->see;
      a.size = v.of->size;
      a.seen = true;
    } else {
      u32 at = v.as.find('@');
      t->name = v.as.from(at).starts("@@@") ? join(v.as.upto(at), v.as.from(at + 2)) : v.as;
    }
  }
  auto here_too = [](Symbol *s) { Symbol *t = real(s).plus; return t->in || t->absolute || t->common; };
  for (Symbol *s : symbols.all) {
    if (!here_too(s) && !s->bind) s->bind = GLOBAL;
    s->used |= s->seen && !s->name.starts(".L") && (here_too(s) || s->bind == WEAK);
    if (s->alias.plus && !here_too(s)) s->used = false;
  }
  for (Section *s : all) if (s->start.used) emit(&s->start);
  for (Symbol *s : wanted) if (!s->bind && !s->index && !s->name.size) emit(s);
  for (Symbol *s : symbols.all) if (s->used && !s->bind) emit(s);
  for (Symbol *g : group) if (Symbol *s = symbols.find(g->name); !s || !s->used) { g->type = NOTYPE; g->absolute = false; g->in = nullptr; emit(g); }
  u32 locals = number;
  for (Symbol *s : symbols.all) if (s->used && s->bind) emit(s);

  out.fill(sizeof(FileHeader));
  u32 symtab = n;
  for (Symbol *g : group) {
    Symbol *s = symbols.find(g->name);
    Header h = {titles.text(".group"), GROUP, 0, 0, out.count, 0, symtab, s && s->used ? s->index : g->index, 4, 4};
    out.put(1, 4);
    for (Section *m : all) if (m->group == g->name) out.put(m->number, 4);
    for (Section *m : all) if (m->group == g->name && m->relas.count) {
      u32 r = symtab + 3;
      for (Section *t : all) { if (t == m) break; if (t->relas.count) r++; }
      out.put(r, 4);
    }
    h.size = out.count - h.at;
    headers.add(h);
  }
  for (Section *s : all) {
    if (s->type != NOBITS) out.align(s->align);
    headers.add({titles.text(s->title), s->type, s->flags, 0, out.count, s->size, 0, 0, s->align, s->each});
    if (s->type != NOBITS) out.copy(s->out.at, s->out.count);
  }
  out.align(8);
  headers.add({titles.text(".symtab"), SYMTAB, 0, 0, out.count, table.count, symtab + 1, locals, 8, sizeof(Sym)});
  out.copy(table.at, table.count);
  headers.add({titles.text(".strtab"), STRTAB, 0, 0, out.count, names.count, 0, 0, 1, 0});
  out.copy(names.at, names.count);
  for (Section *s : all) if (s->relas.count) titles.text(join(".rela", s->title));
  headers.add({titles.text(".shstrtab"), STRTAB, 0, 0, out.count, titles.count, 0, 0, 1, 0});
  out.copy(titles.at, titles.count);
  out.align(8);
  for (Section *s : all) {
    if (!s->relas.count) continue;
    Text t = join(".rela", s->title);
    u32 title = 0;
    while (memcmp(titles.at + title, t.at, t.size + 1)) title++;
    headers.add({title, RELA, INFO_LINK | (s->group.size ? IN_GROUP : 0), 0, out.count, s->relas.count * sizeof(Rela), symtab, s->number, 8, sizeof(Rela)});
    for (Rela r : s->relas) { r.symbol = wanted[r.symbol]->index; out.put(r); }
  }
  FileHeader h = {{0x7F, 'E', 'L', 'F', 2, 1, 1, 3}, 1, 62, 1, 0, 0, out.count, 0, 64, 0, 0, 64, u16(headers.count), u16(symtab + 2)};
  memcpy(out.at, &h, sizeof h);
  out.copy(headers.at, headers.count * sizeof(Header));
  write_file(name, out.at, out.count, 0644);
}

int main(int argc, char **argv) {
  running_as = "as";
  if (argc != 3) fail("as OUT IN");
  for (const char *s = "ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz$."; *s; s++) kinds[u8(*s)] = 1;
  for (int c = 128; c < 256; c++) kinds[c] = 1;
  for (const char *s = "0123456789"; *s; s++) kinds[u8(*s)] = 2;
  instructions_start();
  file = argv[2];
  Text source = read_file(file);
  char *text = make<char>(source.size + 2);     // with a zero on both sides
  memcpy(text + 1, source.at, source.size);
  p = text + 1;
  here = before = section(".text");
  section(".data");
  section(".bss");
  read_all();
  put_functions();
  lay_out();
  for (Section *s : sections.all) fill_in(s);
  write_out(argv[1]);
}
