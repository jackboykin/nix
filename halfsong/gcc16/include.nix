# The headers GCC itself brings: what the language promises, and what the machine can do
{
  kit,
  source,
}: let
  inherit (kit) named printed text tree toFile awk;
  inherit (builtins) attrNames filter match readDir;
  gcc = "${source}/gcc";
  joined = name: files: named name (printed name ([awk "-f" (toFile "join.awk" "1\n")] ++ files));
  only = dir: like: map (h: named h "${dir}/${h}") (filter (h: match like h != null) (attrNames (readDir dir)));
in
  tree "gcc-headers" (
    only "${gcc}/ginclude" "(float|iso646|std(align|arg|atomic|bool|ckdint|countof|def|noreturn)|tgmath|varargs)\\.h"
    ++ only "${gcc}/config/i386" "(.*intrin|cpuid|cet|cross-stdarg|mm3dnow)\\.h"
    ++ [
      (named "stdint.h" "${gcc}/ginclude/stdint-wrap.h")
      (named "stdint-gcc.h" "${gcc}/ginclude/stdint-gcc.h")
      (named "mm_malloc.h" "${gcc}/config/i386/gmm_malloc.h")
      (named "unwind.h" "${source}/libgcc/unwind-generic.h")
      (joined "limits.h" ["${gcc}/limitx.h" "${gcc}/glimits.h" "${gcc}/limity.h"])
      (text "syslimits.h" "#define _GCC_NEXT_LIMITS_H\n#include_next <limits.h>\n#undef _GCC_NEXT_LIMITS_H\n")
    ]
  )
