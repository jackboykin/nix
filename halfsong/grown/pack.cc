// pack OUT [-root DIR]... PACKAGE... -want NAME...: an initrd: of all the names a view of
// PACKAGEs would have, those that are asked for, and what they need in turn. A DIR has what
// belongs outside of /usr. It is an archive (cpio) with the files in it, as there is no store
// yet where it is used.
// A directory needs all in it, a link what it points to, a program its libraries, a unit or a
// rule of udev the programs it starts. A link to what is there comes along: that is how a unit
// is wanted by another, and how a program has two names
#include "tree.h"

static Text directory(Text path) { u32 i = path.size; while (i && path.at[i - 1] != '/') i--; return path.upto(i ? i - 1 : 0); }

// what a path leads to, and through which links
static Node *reach(Text path, List<Node *> *through = nullptr, int links = 0) {
  Node *n = nodes.find("");
  while (path.size) {
    Text word = path.upto(path.find('/'));
    path = path.from(word.size + 1);
    if (!word.size || word == ".") continue;
    if (word == "..") { n = n->up; continue; }
    Node *next = nodes.find(n->name.size ? join(n->name, "/", word) : word);
    if (!next) return nullptr;
    if (!next->is(S_IFLNK)) { n = next; continue; }
    if (links++ > 20) fail("%s: goes around in circles", next->name.at);
    if (through) through->add(next);
    path = next->link[0] == '/' ? join(next->link, "/", path) : join(join(n->name, "/", next->link), "/", path);
    n = nodes.find("");
  }
  return n;
}

static void choose(Node *n);
static bool want(Text path) {
  List<Node *> through;
  Node *n = reach(path, &through);
  if (!n) return false;
  for (Node *l : through) choose(l);
  choose(n);
  return true;
}
static u32 lacking;
static void need(Text path, Node &by) { if (!want(path)) lacking++, fprintf(stderr, "%s: %s needs %s, and nobody has that\n", running_as, by.name.at, join(path, "").at); }

// ---- who needs what

// what a program may load later: {"soname":["a","b"],"priority":"recommended"}, and more of those
static void may_load(Text notes) {
  while (notes.size) {
    Text one = notes.upto(notes.find('}'));
    notes = notes.from(one.size + 1);
    const char *names = strstr(join(one, "").at, "\"soname\":[");
    if (!names || strstr(join(one, "").at, "\"suggested\"")) continue;
    for (Text all = Text(names + 10).upto(Text(names + 10).find(']')); all.size;) {
      Text name = all.from(1).upto(all.from(1).find('"'));
      if (want(join("usr/lib/", name))) break;
      all = all.from(name.size + 3);
    }
  }
}

static void program(Text file, Node &by) {
  const u8 *p = (const u8 *)file.at, *heads = p + get(p + 32, 8);
  u32 count = get(p + 56, 2);
  auto at = [&](u64 address) -> const char * {
    for (const u8 *h = heads; h < heads + count * 56; h += 56)
      if (get(h, 4) == 1 && address - get(h + 16, 8) < get(h + 32, 8)) return file.at + get(h + 8, 8) + address - get(h + 16, 8);
    fail("%s: is broken", by.name.at);
  };
  for (const u8 *h = heads; h < heads + count * 56; h += 56) {
    const u8 *in = p + get(h + 8, 8), *end = in + get(h + 32, 8);
    switch (get(h, 4)) {
    case 2: {                   // the libraries
      const char *names = nullptr;
      Text own;                 // where it says it keeps some of its own
      for (const u8 *d = in; d < end; d += 16) if (get(d, 8) == 5) names = at(get(d + 8, 8));
      for (const u8 *d = in; d < end; d += 16) if (get(d, 8) == 29) own = names + get(d + 8, 8);
      for (const u8 *d = in; d < end; d += 16) if (get(d, 8) == 1) {
        Text name = names + get(d + 8, 8);
        // a library of a program's own is next to those that ask for it
        if (!(own.size && want(join(own, "/", name))) && !want(join("usr/lib/", name))) need(join(directory(by.name), "/", name), by);
      }
      break;
    }
    case 3: need((const char *)in, by); break;          // what starts it
    case 4:                     // notes
      for (u32 step = get(h + 48, 8) == 8 ? 8 : 4; in + 12 <= end;) {
        u32 name = get(in, 4), size = get(in + 4, 4), kind = get(in + 8, 4);
        const u8 *what = in + ((12 + name + step - 1) & -step);
        if (kind == 0x407c0c0a) may_load({(const char *)what, size});
        in = what + ((size + step - 1) & -step);
      }
    }
  }
}

// a line of a unit, or of udev's rules, may start something
static void starts(Text line, bool rule, Node &by) {
  static const char *asks[] = {"RUN+=\"", "RUN{program}+=\"", "PROGRAM=\"", "PROGRAM==\"", "IMPORT{program}=\"", "IMPORT{program}==\""};
  auto one = [&](Text what) {
    bool may = false;
    while (what.size && strchr("-@:+!|", what[0])) { may |= what[0] == '-'; what = what.from(1); }
    u32 n = 0;
    while (n < what.size && !strchr(" \t\"", what.at[n])) n++;
    Text name = what.upto(n);
    if (!name.size || name.find('$') < name.size || name.find('%') < name.size) return;
    if (name[0] != '/') name = join(rule ? "/usr/lib/udev/" : "/usr/bin/", name);
    if (want(name)) return;
    if (!may && !rule) need(name, by);
    else printf("%s: %s would start %s\n", running_as, by.name.at, join(name, "").at);
  };
  if (!rule) { if (u32 n = line.find('='); line.starts("Exec") && n < line.size && !line.starts("ExecSearchPath")) one(line.from(n + 1)); return; }
  if (line[0] == '#') return;
  for (const char *a : asks) for (const char *s = line.at; (s = strstr(s, a)) && s < line.at + line.size;) one(line.from((s += strlen(a)) - line.at));
}

static void choose(Node *n) {
  if (n->chosen) return;
  n->chosen = true;
  for (Node *up = n->up; !up->chosen; up = up->up) up->chosen = true;   // but not what else is there
  if (n->is(S_IFLNK)) {         // to a directory, it is only another way to there
    Node *to = reach(n->name);
    if (to && to->is(S_IFDIR)) for (; !to->chosen; to = to->up) to->chosen = true;
    else if (to) want(n->link[0] == '/' ? n->link : join(directory(n->name), "/", n->link));
    return;
  }
  if (n->is(S_IFDIR)) { for (Node *i : n->in) choose(i); return; }
  bool unit = n->name.starts("usr/lib/systemd/system/"), rule = n->name.starts("usr/lib/udev/rules.d/");
  if (!unit && !rule && !(n->mode & 0111) && n->name.find('.') == n->name.size) return;
  Text file = read_file(join(store, n->from).at);
  if (file.starts("\177ELF")) program(file, *n);
  else if (file.starts("#!")) { Text l = file.from(2).upto(file.from(2).find('\n')); while (l[0] == ' ') l = l.from(1); need(l.upto(l.find(' ')), *n); }
  else if (unit || rule) while (file.size) { Text l = file.upto(file.find('\n')); starts(l, rule, *n); file = file.from(l.size + 1); }
}

// ---- the archive

static void entry(Bytes &b, Text name, u32 number, u32 mode, Text data) {
  char head[111];
  snprintf(head, sizeof head, "070701%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X", number, mode, 0, 0, 1, 1, data.size, 0, 0, 0, 0, name.size + 1, 0);
  b.copy(head, 110); b.text(name); b.align(4);
  b.copy(data.at, data.size); b.align(4);
}
static u32 number;
static void write_down(Bytes &b, Node &n) {
  if (!n.chosen) return;
  if (n.name.size) entry(b, n.name, ++number, n.is(S_IFDIR) ? S_IFDIR | 0755 : n.mode, n.is(S_IFLNK) ? n.link : n.is(S_IFREG) ? read_file(join(store, n.from).at) : Text());
  for (Node *i : n.in) write_down(b, *i);
}

int main(int argc, char **argv) {
  running_as = "pack";
  if (argc < 4) fail("pack OUT [-root DIR]... PACKAGE... -want NAME...");
  store = directory(argv[1]);
  store = join(store, "");
  add("", S_IFDIR | 0555, 0, {}, {});
  add("usr", S_IFDIR | 0555, 0, {}, {});
  List<Text> roots;
  int i = 2;
  for (; i < argc && !(Text(argv[i]) == "-want"); i++) {
    if (Text(argv[i]) == "-root" && i + 1 < argc) { walk(argv[++i], ""); roots.add(argv[i]); }
    else walk(argv[i], "usr");
  }
  if (disagree) fail("%u names have two meanings", disagree);
  for (Text r : roots) for (Node *n : nodes.all) if (!n->is(S_IFDIR) && n->from.starts(join(r.from(store.size), "/"))) choose(n);       // all of those is asked for
  for (i++; i < argc; i++) if (!want(argv[i])) lacking++, fprintf(stderr, "%s: nobody has %s\n", running_as, argv[i]);
  if (lacking) fail("%u things are not there", lacking);
  for (bool more = true; more;) {
    more = false;
    for (Node *n : nodes.all) if (n->is(S_IFLNK) && !n->chosen)
      if (Node *to = reach(n->name); to && to->chosen && !to->is(S_IFDIR)) choose(n), more = true;
  }
  Bytes b;
  write_down(b, *nodes.find(""));
  for (const char *d : (const char *[]){"dev", "proc", "sys", "run", "tmp", "sysroot"}) entry(b, d, ++number, S_IFDIR | 0755, {});
  entry(b, "TRAILER!!!", 0, 0, {});
  b.align(512);
  write_file(argv[1], b.at, b.count, 0444);
  printf("%u names, %u KB\n", number, b.count >> 10);
}
