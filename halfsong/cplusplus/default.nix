# libstdc++: the C++ library, for every version of the language
{
  kit,
  cxx, # like kit.compile, for C++
  gcc16,
  include,
  libc, # its headers, and the kernel's
  libraries,
  crt, # what is before and after everything else
}: let
  inherit (kit) awk generated named printed run text tree;
  inherit (builtins) concatMap filter isString map replaceStrings split;
  source = "${gcc16.source}/libstdc++-v3";
  words = s: filter (w: isString w && w != "") (split "[ \n]+" s);
  config = "${source}/config";

  headers = tree "c++-headers" (
    map (d: named "." "${source}/include/${d}") ["std" "c_global"]
    ++ map (h: named "${h}.h" "${source}/include/c_compatibility/${h}.h") ["complex" "fenv" "math" "stdatomic" "stdbit" "stdckdint" "stdlib" "tgmath"]
    ++ map (d: named d "${source}/include/${d}") ["backward" "debug" "decimal" "experimental" "parallel" "pstl" "tr1" "tr2"]
    ++ map (d: named "${d}/." "${source}/include/${d}") ["bits" "ext"]
    ++ map (h: named h "${source}/libsupc++/${h}") ["cxxabi.h" "typeinfo" "new" "compare" "exception" "initializer_list"]
    ++ map (h: named "bits/${h}.h" "${source}/libsupc++/${h}.h") (words "cxxabi_init_exception exception exception_defines cxxabi_forced exception_ptr nested_exception atomic_lockfree_defines hash_bytes")
    ++ map (h: named "ext/${h}" "${source}/include/backward/${h}") ["hash_set" "hash_map"]
    ++ map (h: named "bits/${h}.h" "${source}/include/precompiled/${h}.h") ["stdc++" "stdtr1c++" "extc++"]
    ++ map (h: named "bits/${baseNameOf h}.h" "${config}/${h}.h") (words "os/generic/error_constants os/gnu-linux/os_defines os/gnu-linux/ctype_base os/gnu-linux/ctype_inline locale/gnu/messages_members locale/gnu/time_members cpu/generic/cxxabi_tweaks cpu/generic/atomic_word cpu/generic/cpu_defines cpu/i486/opt/bits/opt_random")
    ++ [
      (named "ext/opt_random.h" "${config}/cpu/i486/opt/ext/opt_random.h")
      (named "bits/c++locale.h" "${config}/locale/gnu/c_locale.h")
      (named "bits/c++io.h" "${config}/io/c_io_stdio.h")
      (named "bits/basic_file.h" "${config}/io/basic_file_stdio.h")
      (named "bits/c++allocator.h" "${config}/allocator/new_allocator_base.h")
      (generated "bits/c++config.h" [awk "-f" ./config.awk "${source}/include/bits/c++config" ./config.h])
      (generated "bits/gthr.h" [awk "-f" ./threads.awk "${gcc16.source}/libgcc/gthr.h"])
      (generated "bits/gthr-single.h" [awk "-f" ./threads.awk "${gcc16.source}/libgcc/gthr-single.h"])
      (generated "bits/gthr-posix.h" [awk "-f" ./threads.awk "${gcc16.source}/libgcc/gthr-posix.h"])
      (text "bits/gthr-default.h" "#include <bits/gthr-posix.h>\n")
    ]
  );

  own = tree "libstdc++-config" [
    (named "config.h" ./config.h)
    (text "bits/largefile-config.h" "")
    (generated "tzdata.zi.h" [awk "-f" ./zones.awk "${source}/src/c++20/tzdata.zi"])
    (named "bits/compatibility.h" "${config}/abi/compatibility.h")
    (named "bits/c++locale_internal.h" "${gnu}/c++locale_internal.h")
    (named "gthr-default.h" "${gcc16.source}/libgcc/gthr-posix.h")
  ];
  frame = ["-fno-omit-frame-pointer" "-mno-omit-leaf-frame-pointer" "-mtls-dialect=gnu2"];
  system = concatMap (d: ["-isystem" d]) ([include] ++ libc);
  flags = ["-O2" "-fPIC" "-ffunction-sections" "-fdata-sections" "-D_GLIBCXX_SHARED" "-DPIC" "-D_GNU_SOURCE" "-nostdinc" "-nostdinc++" "-fmacro-prefix-map=${gcc16.source}/="] ++ frame;
  object = how: more: name: file: run "${name}.o" kit.as [(how "${name}.s" (flags ++ more) file)];
  language = standard: ["-std=gnu++${standard}" "-fno-implicit-templates"];
  reads = ["-I${gcc16.source}/libgcc" "-I${own}" "-I${headers}" "-I${headers}/backward" "-I${source}/libsupc++"] ++ system;
  plus = standard: more: object cxx (language standard ++ more ++ reads);
  each = standard: more: dir: names: map (n: plus standard more (replaceStrings ["+"] ["x"] n) "${dir}/${n}.cc") (words names);
  implicit = ["-fimplicit-templates"];
  old = ["-D_GLIBCXX_USE_CXX11_ABI=0"] ++ implicit;      # strings as they were before C++11
  gnu = "${config}/locale/gnu";

  parts =
    each "98" [] "${source}/src/c++98" "compatibility compatibility-debug_list compatibility-debug_list-2"
    ++ each "11" [] "${source}/src/c++11" "compatibility-atomic-c++0x compatibility-c++0x compatibility-chrono compatibility-condvar compatibility-thread-c++0x"
    ++ each "17" [] "${source}/libsupc++" ''
      atexit_arm array_type_info atexit_thread bad_alloc bad_array_length bad_array_new class_type_info bad_cast bad_typeid del_ops
      del_opnt del_op del_opvnt del_opvs dyncast del_opv eh_alloc eh_arm eh_aux_runtime eh_call eh_catch eh_exception eh_globals
      eh_personality eh_term_handler eh_ptr eh_terminate eh_tm eh_throw eh_type eh_unex_handler enum_type_info function_type_info
      fundamental_type_info guard guard_error hash_bytes new_handler nested_exception new_op new_opv new_opnt new_opvnt new_opa
      new_opant new_opva new_opvant del_opa del_opvant del_opant del_opsa del_opva del_opvsa pbase_type_info pmem_type_info
      pointer_type_info pure si_class_type_info tinfo tinfo2 vec vmi_class_type_info vterminate''
    ++ each "98" [] "${source}/src/c++98" ''
      mt_allocator pool_allocator bitmap_allocator codecvt complex_io hashtable_tr1 ios_failure ios_init list_associated ios_locale
      hash_tr1 globals_io list-aux list list_associated-2 list-aux-2 locale math_stubs_float locale_facets stdexcept
      math_stubs_long_double strstream tree istream istream-string streambuf valarray cow-istream-string allocator-inst ext-inst misc-inst''
    ++ each "98" (["-D_GLIBCXX_CONCEPT_CHECKS"] ++ implicit) "${source}/src/c++98" "concept-inst"
    ++ each "98" ["-D_GLIBCXX_PARALLEL"] "${source}/src/c++98" "parallel_settings"
    ++ each "98" [] gnu "codecvt_members collate_members messages_members monetary_members numeric_members time_members"
    ++ map (n: plus "98" old "${n}_cow" "${gnu}/${n}.cc") (words "collate_members messages_members monetary_members numeric_members")
    ++ [
      (plus "98" implicit "cxxlocale" "${gnu}/c_locale.cc")
      (run "ios_failure.o" kit.as [(printed "ios_failure.s" [awk "-f" ./failure.awk (cxx "ios_failure.cc.s" (flags ++ language "11" ++ reads) "${source}/src/c++11/cxx11-ios_failure.cc")])])
      (plus "11" [] "basic_file" "${config}/io/basic_file_stdio.cc")
      (plus "17" ["-fwrapv"] "atomicity" (kit.toFile "atomicity.cc" "#include \"${config}/cpu/generic/atomicity_builtins/atomicity.h\"\n"))
      (object kit.compile (["-DHAVE_CONFIG_H" "-DIN_GLIBCPP_V3" "-I${own}" "-I${gcc16.source}/libiberty" "-I${gcc16.source}/include"] ++ system) "cp-demangle" "${gcc16.source}/libiberty/cp-demangle.c")
    ]
    ++ each "11" [] "${config}/os/gnu-linux" "ctype_configure_char"
    ++ each "11" [] gnu "ctype_members"
    ++ each "11" [] "${source}/src/c++11" ''
      assert_fail chrono placeholders condition_variable cow-stdexcept cow-system_error debug ctype future functexcept functional
      hash_c++0x futex ios ios_errcat mutex random regex shared_ptr snprintf_lite system_error thread cow-locale_init cow-shim_facets
      cxx11-hash_tr1 cxx11-shim_facets cxx11-stdexcept cow-fstream-inst cow-sstream-inst cow-string-inst cow-string-io-inst
      cow-wstring-inst cow-wstring-io-inst cxx11-locale-inst cxx11-wlocale-inst sso_string ext11-inst fstream-inst ios-inst
      iostream-inst istream-inst locale-inst ostream-inst sstream-inst streambuf-inst string-inst string-io-inst wlocale-inst
      wstring-inst wstring-io-inst''
    ++ each "11" ["-fchar8_t"] "${source}/src/c++11" "limits codecvt locale_init localename"
    ++ each "11" implicit "${source}/src/c++11" "hashtable_c++0x"
    ++ each "17" implicit "${source}/src/c++17" ''
      floating_from_chars fs_dir floating_to_chars fs_ops fs_path memory_resource cow-fs_dir cow-fs_path cow-fs_ops string-inst
      ostream-inst cow-string-inst''
    ++ each "20" implicit "${source}/src/c++20" "atomic clock sstream-inst string-inst syncbuf cow-string-inst tzdb"
    ++ each "20" (implicit ++ ["-fexec-charset=UTF-8"]) "${source}/src/c++20" "format-inst"
    ++ each "26" (implicit ++ ["-fno-access-control"]) "${source}/src/c++20" "format";

  versions = printed "libstdc++.map" [awk "-f" ./versions.awk "${config}/abi/post/x86_64-linux-gnu/baseline_symbols.txt"];
in {
  inherit headers parts;
  libstdcxx = run "libstdc++.so.6" kit.ld (["-shared" "-name" "libstdc++.so.6" "-map" versions crt.begin] ++ parts ++ libraries ++ [crt.end]);
}
