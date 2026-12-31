# The list of what every libstdc++ gives since GCC 3.4, to a map
{ sub(/^(FUNC|OBJECT|TLS|NOTYPE|IFUNC)(:[0-9]+)?:/, "") }
/^[^@]+@@?[^@]+$/ && !/^(GLIBCXX|CXXABI)_[^@]*@/ {
  at = index($0, "@"); name = substr($0, 1, at - 1); version = substr($0, at + 1); old = !sub(/^@/, "", version)
  if (!(version in names)) { versions[++count] = version; names[version] = "" }
  if (!old) names[version] = names[version] "    " name ";\n"
}
END {
  names["GLIBCXX_3.4.11"] = names["GLIBCXX_3.4.11"] "    _ZSt11__once_call;\n    _ZSt15__once_callable;\n"     # the list leaves out what each thread has its own of
  for (i = 1; i <= count; i++) print versions[i] " {\n  global:\n" names[versions[i]] (i == 1 ? "  local:\n    *;\n" : "") "};"
}
