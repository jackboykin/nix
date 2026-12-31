# glibc's Versions files: who may use which name, and since when. want is a library, for
# its map; or all, for abi-versions.awk; or first, for first-versions.h. Whatever is older
# than x86-64 counts as old as that.
function newer(a, b,  x, y, i, n) {
  if ((a ~ /^GLIBC_[0-9]/) != (b ~ /^GLIBC_[0-9]/)) return b ~ /^GLIBC_[0-9]/
  if (a !~ /^GLIBC_[0-9]/) return a > b
  n = split(substr(a, 7), x, "."); split(substr(b, 7), y, ".")
  for (i = 1; i <= 3; i++) if (x[i] + 0 != y[i] + 0) return x[i] + 0 > y[i] + 0
  return 0
}
function keep(list, n, v,  i) {         # in order, once each; how many there are
  for (i = 1; i <= n; i++) if (list[i] == v) return n
  for (i = n; i > 0 && newer(list[i], v); i--) list[i + 1] = list[i]
  list[i + 1] = v
  return n + 1
}
function known_as(v) { return v ~ /^GLIBC_[0-9]/ && newer("GLIBC_2.2.5", v) ? "GLIBC_2.2.5" : v }
function hash(s,  h, i, top) {          # as ELF has it
  h = 0
  for (i = 1; i <= length(s); i++) {
    h = h * 16 + code[substr(s, i, 1)]
    top = int(h / 268435456) % 16
    h = h % 268435456
    if (top) h = flip(h, top)
  }
  return h
}
function flip(h, top,  low, bit, out) { # the bits at 4 to 7, changed where top has them
  low = int(h / 16) % 16
  out = 0
  for (bit = 1; bit < 16; bit *= 2) if (int(low / bit) % 2 != int(top / bit) % 2) out += bit
  return h - low * 16 + out * 16
}
BEGIN {
  chars = "0123456789"; for (i = 1; i <= 10; i++) code[substr(chars, i, 1)] = 47 + i
  chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"; for (i = 1; i <= 26; i++) code[substr(chars, i, 1)] = 64 + i
  code["_"] = 95; code["."] = 46
}
/^[ \t]*#/ || !NF { next }
$2 == "{" && !depth { lib = $1; if (!(lib in seen)) { seen[lib] = 1; libs[++lib_count] = lib }; depth = 1; next }
$2 == "{" { count = keep(every, count, $1); version = known_as($1); depth = 2; next }
$1 ~ /^}/ { depth--; next }
{
  for (i = 1; i <= NF; i++) {
    if ($i ~ /^}/) { depth--; continue }
    sym = $i; sub(/;/, "", sym)
    if (sym ~ /^__placeholder/) sym = ""
    if ((lib, version, sym) in had) continue
    had[lib, version, sym] = 1
    names[lib, version] = names[lib, version] (sym == "" ? "" : " " sym ";")
  }
}
END {
  if (want == "first" || want == "all") for (l = 1; l <= lib_count; l++) show(libs[l])
  else show(want)
}
function show(lib,  v, version, before, chained, n, sym, i, s, macro, under) {
  if (want == "all") print lib " {"
  for (v = 1; v <= count; v++) {
    version = every[v]
    if (want == "all") print "  " version (known_as(version) == version ? "" : " = " known_as(version))
    if (!((lib, version) in names)) continue
    if (want == lib) {
      chained = before != "" && version ~ /^GLIBC_[0-9]/
      print version " {\n  global:\n   " names[lib, version] "\n  local:\n    *;\n}" (chained ? " " before : "") ";"
      before = version
    }
    if (want != "first" || version !~ /^GLIBC_[0-9]/) continue
    n = split(names[lib, version], sym, " ")
    for (i = 1; i <= n; i++) {
      s = sym[i]; sub(/;/, "", s)
      if (s !~ /^[A-Za-z0-9_]+$/ || (lib, s) in known) continue
      known[lib, s] = 1
      macro = "#define FIRST_VERSION_" lib "_" s; under = version; gsub(/\./, "_", under)
      print macro "_STRING \"" version "\"\n" macro "_HASH " hash(version) "\n" macro " " under
    }
  }
  if (want == "all") print "}"
}
