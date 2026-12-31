// ar OUT IN...: object files in one, with a list of the names each of them gives
#include "base.h"

int main(int argc, char **argv) {
  running_as = "ar";
  if (argc < 3) fail("ar OUT IN...");
  struct Member { Text name, data; u32 at; };
  struct Given { Text name; u32 member; };
  List<Member> members;
  List<Given> given;
  Bytes long_names;
  u32 names_size = 0;
  for (int i = 2; i < argc; i++) {
    const char *slash = strrchr(argv[i], '/');
    Text name = slash ? slash + 1 : argv[i];
    if (name.size > 33 && name[32] == '-') name = name.from(33);        // what the store put before it
    Text data = read_file(argv[i]);
    const u8 *b = (const u8 *)data.at;
    FileHeader &f = *(FileHeader *)b;
    if (data.size < sizeof f || get(b, 4) != 0x464C457F) fail("%s: not an object file", argv[i]);
    Header *h = (Header *)(b + f.sections);
    for (u32 s = 0; s < f.section_count; s++) {
      if (h[s].type != SYMTAB) continue;
      Sym *y = (Sym *)(b + h[s].at);
      for (u32 k = h[s].info; k < h[s].size / sizeof(Sym); k++) {
        if (!y[k].section) continue;
        Text n = (const char *)b + h[h[s].link].at + y[k].name;
        given.add({n, members.count});
        names_size += n.size + 1;
      }
    }
    members.add({name, data});
  }
  Bytes out;
  auto member = [&](Text name, u32 size) {
    char line[61];
    snprintf(line, sizeof line, "%-16.*s%-12d%-6d%-6d%-8o%-10u`\n", int(name.size), name.at, 0, 0, 0, 0100644, size);
    out.copy(line, 60);
  };
  auto even = [&] { if (out.count & 1) out.add('\n'); };
  auto big = [&](u32 v) { for (int s = 24; s >= 0; s -= 8) out.add(v >> s); };
  for (Member &m : members)
    if (m.name.size > 15) { u32 at = long_names.count; long_names.copy(m.name.at, m.name.size); long_names.put(0x0A2F, 2); char *s = make<char>(16); snprintf(s, 16, "/%u", at); m.name = s; }
    else m.name = join(m.name, "/");
  u32 index = 4 + 4 * given.count + names_size, at = 8 + 60 + index + (index & 1);
  if (long_names.count) at += 60 + long_names.count + (long_names.count & 1);
  for (Member &m : members) { m.at = at; at += 60 + m.data.size + (m.data.size & 1); }
  out.copy("!<arch>\n", 8);
  member("/", index);
  big(given.count);
  for (Given &g : given) big(members[g.member].at);
  for (Given &g : given) { out.copy(g.name.at, g.name.size); out.add(0); }
  even();
  if (long_names.count) { member("//", long_names.count); out.copy(long_names.at, long_names.count); even(); }
  for (Member &m : members) { member(m.name, m.data.size); out.copy(m.data.at, m.data.size); even(); }
  write_file(argv[1], out.at, out.count, 0644);
}
