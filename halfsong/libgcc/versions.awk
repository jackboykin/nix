# What libgcc lets others see, and since when: the preprocessed .ver files to a map. A name
# may be said again, and the last time counts
/^#/ || !NF { next }
$1 == "%inherit" { before[$2] = $3; next }
$2 == "{" { version = $1; if (version != "%exclude" && !(version in seen)) { seen[version] = 1; versions[++count] = version }; next }
$1 == "}" { next }
!($1 in since) { names[++many] = $1 }
{ since[$1] = version }
END {
  for (left = count; left > 0;)         # one that another builds on goes first
    for (i = 1; i <= count; i++) {
      v = versions[i]
      if (v in done || v in before && before[v] in seen && !(before[v] in done)) continue
      done[v] = 1; left--
      print v " {\n  global:"
      for (n = 1; n <= many; n++) if (since[names[n]] == v) print "    " names[n] ";"
      print v in before && before[v] in seen ? "} " before[v] ";" : "  local:\n    *;\n};"
    }
}
