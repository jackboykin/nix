# The headers of GCC 5.5's C++ library, where its programs look for them.
{
  kit,
  source,
}: let
  inherit (kit) generated named text tree;
  lib = "${source}/libstdc++-v3";
in
  tree "stdcxx" (
    map (d: named "." "${lib}/include/${d}") ["std" "c_global"]
    ++ map (h: named "bits/${h}" "${lib}/include/bits/${h}") (builtins.filter (h: h != "c++config") (builtins.attrNames (builtins.readDir "${lib}/include/bits")))
    ++ map (d: named d "${lib}/include/${d}") ["ext" "backward" "debug"]
    ++ map (h: named h "${lib}/libsupc++/${h}") ["exception" "initializer_list" "new" "typeinfo" "cxxabi.h"]
    ++ [
      
      # configure fills in the lines that define nothing, and closes it
      (generated "bits/c++config.h" [
        kit.awk
        ''
          BEGIN { print "#include \"${./config.h}\"" }
          /define __GLIBCXX__$/ { $0 = $0 " 20171010" }
          /define _GLIBCXX_(EXTERN_TEMPLATE|HAVE_ATTRIBUTE_VISIBILITY|INLINE_VERSION) *$/ { $0 = $0 " 0" }
          /define _GLIBCXX_USE_(DUAL|CXX11)_ABI$/ { $0 = $0 " 1" }
          { print }
          END { print "#endif" }
        ''
        "${lib}/include/bits/c++config"
      ])
    ]
    ++ map (h: named "bits/${h}" "${lib}/libsupc++/${h}") ["cxxabi_forced.h" "exception_defines.h" "exception_ptr.h" "hash_bytes.h" "nested_exception.h" "atomic_lockfree_defines.h"]
    ++ map (h: named "bits/${h}" "${lib}/config/os/generic/${h}") ["ctype_base.h" "ctype_inline.h" "os_defines.h"]
    ++ map (h: named "bits/${h}" "${lib}/config/cpu/generic/${h}") ["cpu_defines.h" "cxxabi_tweaks.h" "atomic_word.h"]
    ++ [
      (named "bits/gthr.h" "${source}/libgcc/gthr.h")
      (named "bits/gthr-default.h" "${source}/libgcc/gthr-single.h")
      (named "bits/error_constants.h" "${lib}/config/os/generic/error_constants.h")
      (named "bits/c++locale.h" "${lib}/config/locale/generic/c_locale.h")
      (named "bits/c++allocator.h" "${lib}/config/allocator/new_allocator_base.h")
    ]
  )
