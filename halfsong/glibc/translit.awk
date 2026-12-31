# C-translit.h.in to C-translit.h: "what it is" "what to write for it", one after another in
# two long strings, and where each begins
/^"/ {
  match($0, /^"([^"\\]|\\.)*"/); from[++n] = substr($0, 2, RLENGTH - 2)
  $0 = substr($0, RLENGTH + 1); sub(/^[ \t]+/, "")
  match($0, /^"([^"\\]|\\.)*"/); to[n] = substr($0, 2, RLENGTH - 2)
}
function size(s) { gsub(/\\x[0-9a-fA-F]+/, "x", s); gsub(/\\./, "x", s); return length(s) }
END {
  print "#include <stdint.h>\n#define NTRANSLIT " n
  print "static const uint32_t translit_from_idx[] = {"
  for (i = 1; i <= n; i++) { print at + 0 ","; at += size(from[i]) + 1 }
  print "};\nstatic const wchar_t translit_from_tbl[] ="
  for (i = 1; i <= n; i++) print "L\"" from[i] "\"" (i < n ? " L\"\\0\"" : ";")
  print "static const uint32_t translit_to_idx[] = {"
  for (i = 1; i <= n; i++) { print then + 0 ","; then += size(to[i]) + 2 }
  print "};\nstatic const wchar_t translit_to_tbl[] ="
  for (i = 1; i <= n; i++) print "L\"" to[i] "\\0\"" (i < n ? " L\"\\0\"" : ";")
}
