# A header of the kernel's, for those outside it: without the marks only it reads, and with
# names that a program cannot have taken
{
  gsub(/__(user|force|iomem)[ \t]+/, "")
  gsub(/__attribute_const__/, "")
  gsub(/__ASSEMBLY__/, "__ASSEMBLER__")
  if ($0 ~ /^#include <linux\/compiler.h>/) next
  if ($0 ~ /^#ifndef __EXPORTED_HEADERS__/) $0 = "#if 0"
  sub(/^#ifndef[ \t]+_UAPI/, "#ifndef "); sub(/^#define[ \t]+_UAPI/, "#define ")
  while (match($0, /(^|[^a-zA-Z0-9_])__packed([^a-zA-Z0-9_]|$)/)) $0 = substr($0, 1, RSTART - 1) swap(substr($0, RSTART, RLENGTH), "__packed", "__attribute__((packed))") substr($0, RSTART + RLENGTH)
  for (i = 1; i <= 3; i++) {
    word = i == 1 ? "inline" : i == 2 ? "asm" : "volatile"
    while (match($0, "(^|[ \t(])" word "([ \t(]|$)")) $0 = substr($0, 1, RSTART - 1) swap(substr($0, RSTART, RLENGTH), word, "__" word "__") substr($0, RSTART + RLENGTH)
  }
  print
}
function swap(s, from, to,  i) { i = index(s, from); return substr(s, 1, i - 1) to substr(s, i + length(from)) }
