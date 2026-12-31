# X.sym, names and what they stand for, to C whose assembly says how much each is
BEGIN { print "#define GEN_AS_CONST_HEADERS 1" }
/^--/ { next }
/^#/ || !NF { print; next }
{
  if (!inside++) print "void constants(void) {"
  name = $1
  sub(/^[ \t]*[^ \t]+[ \t]*/, "")
  print "asm(\"@" name " %0\" : : \"i\" ((long)(" ($0 == "" ? name : $0) ")));"
}
END { print "}" }
