# The dl-tunables.list files, what GLIBC_TUNABLES may set, to dl-tunable-list.h
/^[ \t]*#/ || !NF { next }
$2 == "{" { level++; at[level] = $1; if (level == 3) put($1); next }
$1 == "}" { level--; next }
level == 2 { put($1); next }
{ what = $1; sub(/:$/, "", what); sub(/^[^:]*:[ \t]*/, ""); sub(/[ \t]+$/, ""); say[name, what] = $0 }

function put(last,  i) {        # kept in order
  name = at[1] ", " at[2] ", " last
  if (name in known) return
  known[name] = 1
  for (i = count++; i > 0 && names[i] > name; i--) names[i + 1] = names[i]
  names[i + 1] = name
  if (length(name) - 2 > longest) longest = length(name) - 2
}
function or(value, other) { return value == "" ? other : value }
END {
  low["INT_32"] = "INT32_MIN"; high["INT_32"] = "INT32_MAX"
  high["SIZE_T"] = "SIZE_MAX"
  print "typedef enum {"
  for (i = 1; i <= count; i++) print "  TUNABLE_ENUM_NAME(" names[i] "),"
  print "} tunable_id_t;\n#ifdef TUNABLES_INTERNAL\n# define TUNABLE_NAME_MAX " longest + 1
  for (i = 1; i <= count; i++) if (length(say[names[i], "env_alias"]) > alias) alias = length(say[names[i], "env_alias"])
  print "# define TUNABLE_ALIAS_MAX " alias + 1 "\n# include \"dl-tunable-types.h\""
  print "static tunable_t tunable_list[] attribute_relro __attribute_used__ = {"
  for (i = 1; i <= count; i++) {
    n = names[i]
    type = or(say[n, "type"], "STRING")
    first = say[n, "default"]
    if (first != "") first = type == "STRING" ? ".strval = \"" first "\"" : ".numval = " first
    alias = say[n, "env_alias"]
    print "  {TUNABLE_NAME_S(" n "), {TUNABLE_TYPE_" type ", " or(say[n, "minval"], or(low[type], "0")) ", " or(say[n, "maxval"], or(high[type], "0")) "}, {" first "}, {" first "}, false, false, " (alias == "" ? "{0}" : "\"" alias "\"") "},"
  }
  print "};\nstatic const tunable_id_t tunable_env_alias_list[] = {"
  for (i = 1; i <= count; i++) if (say[names[i], "env_alias"] != "") print "  TUNABLE_ENUM_NAME(" names[i] "),"
  print "};\n#endif"
}
