# What busybox is made of, for the applets that are wanted. Its sources say it themselves, in
# lines that begin with //config: //applet: and //kbuild:. want is autoconf, for the header
# with every choice, or files, for clang, each after root. Of what an applet can do besides,
# what is on unless one says otherwise is on; choices is what is said otherwise
BEGIN {
  n = split(applets, a, " "); for (i = 1; i <= n; i++) wanted[a[i]] = 1
  n = split(choices, a, " "); for (i = 1; i <= n; i++) { split(a[i], b, "="); chosen[b[1]] = b[2] }
}
FNR == 1 { dir = FILENAME; sub(/\/[^\/]*$/, "", dir); dir = substr(dir, length(root) + 2); own = FILENAME ~ /\.c$/; config = "" }
sub(/^\/\/applet:/, "") {
  gsub(/[ \t]/, "")
  if (match($0, /^[ \t]*IF_[A-Z0-9_]+\(/)) {
    name = substr($0, RSTART, RLENGTH - 1); sub(/^[ \t]*IF_/, "", name)
    applet = $0; sub(/^[^(]*\([A-Z_]*\(/, "", applet); sub(/,.*/, "", applet)
    is_applet[name] = 1
    if (applet in wanted) { on[name] = 1; used[FILENAME] = used[dir] = 1; found[applet] = 1 }
  }
  next
}
sub(/^\/\/kbuild:/, "") || FILENAME ~ /Kbuild.src$/ {
  sub(/#.*/, "")
  if (more) { $0 = "COMMON_FILES:= " $0; more = 0 }
  if ($1 == "COMMON_FILES:=") { for (i = 2; i <= NF; i++) if ($i == "\\") more = 1; else common = common " " $i; next }
  if ($1 !~ /^lib-/ || $2 !~ /^[+:]=$/) next
  n = split($3 == "$(COMMON_FILES)" ? common : $0, part, " ")
  for (i = 1; i <= n; i++) if (part[i] ~ /\.o$/) { objects++; object[objects] = dir "/" part[i]; sub(/\.o$/, part[i] ~ /x86-/ ? ".S" : ".c", object[objects]); when[objects] = $1 }
  next
}
own && !sub(/^\/\/config:/, "") { next }
$1 == "config" && NF == 2 { config = $2; if (!(config in from)) { configs++; order[configs] = config; from[config] = own ? FILENAME : FILENAME ~ /Config\.src$/ && dir != "libbb" ? dir : "" }; next }
config == "" { next }
$1 ~ /^(bool|int|hex|string)$/ && !(config in type) { type[config] = $1; next }
$1 == "default" && !(config in value) { value[config] = $2; next }
$1 == "help" { config = "" }
END {
  for (a in wanted) if (!(a in found)) { print "busybox has no " a > "/dev/stderr"; missing = 1 }
  if (missing) exit 1
  for (i = 1; i <= configs; i++) {
    c = order[i]
    if (c in chosen) v = chosen[c]
    else if (type[c] != "bool") v = value[c] == "" ? (type[c] == "string" ? "\"\"" : 0) : value[c]
    else if (c in is_applet) v = c in on ? "y" : "n"
    else v = value[c] == "y" && (from[c] == "" || from[c] in used) ? "y" : "n"
    is[c] = v
    if (want != "autoconf") continue
    yes = v != "n"
    print (yes ? "#define CONFIG_" c " " (v == "y" ? 1 : v) : "#undef CONFIG_" c) "\n#define ENABLE_" c " " yes + 0
    print "#define IF_" c "(...)" (yes ? " __VA_ARGS__" : "") "\n#define IF_NOT_" c "(...)" (yes ? "" : " __VA_ARGS__")
  }
  if (want != "files") exit 0
  for (i = 1; i <= objects; i++) {
    w = when[i]
    if (w != "lib-y") { sub(/^lib-\$\(CONFIG_/, "", w); sub(/\)$/, "", w); if (!(w in is) || is[w] == "n") continue }
    if (!(object[i] in done)) { done[object[i]] = 1; print root "/" object[i] }
  }
}
