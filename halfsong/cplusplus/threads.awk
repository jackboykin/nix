# libgcc's gthr headers, with names that a program cannot have taken
{
  gsub(/SUPPORTS_WEAK/, "__GXX_WEAK__")
  if (/^#/) { gsub(/GTHREAD_USE_WEAK/, "_GLIBCXX_&"); gsub(/HIDE_EXPORTS/, "_GLIBCXX_&"); gsub(/GCC_GTHR[A-Z_]*_H/, "_GLIBCXX_&") }
  sub(/"gthr-default.h"/, "<bits/gthr-default.h>")
  print
}
