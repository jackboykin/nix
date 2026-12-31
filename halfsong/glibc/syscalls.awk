# The syscalls.list files, the more particular first, to the assembly of the one that is
# wanted. A list says: its file, who calls it, the syscall, what it takes, its name, and
# other names for it, with @ those of old
{ sub(/#.*/, "") }
$1 != want || done { next }
{
  done = 1
  takes = $4
  if ($3 != "-") {
    quiet = takes ~ /^E/; bare = takes ~ /^V/
    sub(/^[EV]:?/, "", takes)
    if (takes ~ /:/) count = length(takes) - index(takes, ":"); else count = takes
    for (i = index(takes, ":") + 1; index(takes, ":") && i <= length(takes); i++) if (substr(takes, i, 1) == "U") wide[++wides] = i - index(takes, ":")
    print "#define SYSCALL_NAME " $3 "\n#define SYSCALL_NARGS " count "\n#define SYSCALL_ULONG_ARG_1 " wide[1] + 0 "\n#define SYSCALL_ULONG_ARG_2 " wide[2] + 0
    print "#define SYSCALL_SYMBOL " $5 "\n#define SYSCALL_NOERRNO " quiet + 0 "\n#define SYSCALL_ERRVAL " bare + 0 "\n#include <syscall-template.S>"
  }
  print "#include <shlib-compat.h>"
  for (i = 6; i <= NF; i++) {
    at = index($i, "@")
    if ($i ~ /^!/) { name = substr($i, 2); print "strong_alias (" $5 ", " name ")\nhidden_def (" name ")"; continue }
    if (!at) { print "weak_alias (" $5 ", " $i ")\nhidden_weak (" $i ")"; continue }
    name = substr($i, 1, at - 1); version = substr($i, at + 1); old = !sub(/^@/, "", version)
    gsub(/\./, "_", version)
    if (old && (colon = index(version, ":"))) print "#if SHLIB_COMPAT (libc, " substr(version, 1, colon - 1) ", " substr(version, colon + 1) ")"
    else colon = 0
    if (colon) version = substr(version, 1, colon - 1)
    source = $5
    if (versions++) { source = $5 "_" versions - 1; print "strong_alias (" $5 ", " source ")" }
    print (old ? "compat_symbol" : "versioned_symbol") " (libc, " source ", " name ", " version ")"
    if (colon) print "#endif"
  }
}
END { if (!done) { print "nobody lists " want; exit 1 } }
