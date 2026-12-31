# GCC 5.5: the smallest that can build today's. It is C++, compiled by our GCC 4.2.4.
{
  kit,
  cxx, # like kit.compile, for C++
}: let
  inherit (kit) generated include includes left named object printed text toFile tree;

  source = fetchTarball {
    url = "https://ftpmirror.gnu.org/gnu/gcc/gcc-5.5.0/gcc-5.5.0.tar.xz";
    sha256 = "sha256-WZIXsiUc+1wkHK9S46l2S6rlJFI+WlqZ6QtKSPnZwgs=";
  };
  gcc = "${source}/gcc";
  files = import ./files.nix;

  # ---- how things are compiled

  runtime = [(object [] ../libc/runtime.c)];
  program = name: objects: kit.program name (objects ++ iberty ++ runtime);
  dirs = map (d: "-I${d}");
  flags = headers:
    ["-DHAVE_CONFIG_H" "-DIN_GCC" "-DBASEVER=\"5.5.0\"" "-DDATESTAMP=\"\"" "-DDEVPHASE=\"\"" "-DREVISION=\"\"" "-DPKGVERSION=\"(GNU) \"" "-DBUGURL=\"\"" "-nostdinc" "-nostdinc++"]
    ++ dirs [headers gcc "${gcc}/c" "${gcc}/cp" "${gcc}/c-family" "${gcc}/config" "${source}/include" "${source}/libcpp/include" "${source}/libdecnumber" "${source}/libdecnumber/bid" "${source}/zlib" "${source}/libbacktrace" ./maths ./cxx];
  objectxx = headers: kit.objectBy cxx (["-fno-exceptions" "-fno-rtti"] ++ flags headers);
  plain = dirs ["${headers.fixed}" "${source}/libcpp" "${source}/libcpp/include" "${source}/include" "${source}/libdecnumber" "${source}/libdecnumber/bid" "${source}/libiberty"];
  c = dir: map (f: object (["-DHAVE_CONFIG_H" "-DHAVE_ALLOCA_H"] ++ plain) "${source}/${dir}/${f}.c");
  iberty = c "libiberty" files.iberty;
  cpp = map (f: kit.objectBy cxx (["-DHAVE_CONFIG_H" "-nostdinc" "-nostdinc++" "-fno-exceptions" "-fno-rtti"] ++ plain ++ dirs [./cxx]) "${source}/libcpp/${f}.c") files.cpp;

  part = headers: file: kit.objectBy cxx (["-DGENERATOR_FILE" "-fno-exceptions" "-fno-rtti"] ++ flags headers) file;
  parts = headers: map (p: part headers "${gcc}/${p}.c");
  maker = headers: name: with': program name (parts headers ([name] ++ with'));

  # ---- headers, in the order they come to be

  opt = kind: [kit.awk "-f" "${gcc}/opt-functions.awk" "-f" "${gcc}/opt-read.awk" "-f" "${gcc}/${kind}-gen.awk" "-v" "header_name=config.h system.h coretypes.h options.h tm.h" options];
  options = printed "options.list" ([kit.awk "-f" "${gcc}/opt-gather.awk"]
    ++ map (f: "${gcc}/${f}.opt") ["lto/lang" "c-family/c" "common" "config/fused-madd" "config/i386/i386" "config/gnu-user" "config/linux" "config/linux-android"]);

  first = name: maker headers.constant name ["errors"];
  md = name: maker headers.constant name ["read-md" "errors"];
  rtl = headers: name:
    program name (parts headers [name "rtl" "read-rtl" "ggc-none" "vec" "gensupport" "print-rtl" "read-md" "errors"]
      ++ [(part headers (printed "min-insn-modes.c" [(first "genmodes") "-m"]))]);
  machine = ["${gcc}/common.md" "${gcc}/config/i386/i386.md"];
  hooks = kind: [(first "genhooks") kind];
  insn = kind: [(rtl headers.early "gen${kind}")] ++ machine ++ [conditions];

  headers = {
    fixed = tree "headers-fixed" [
      (named "config.h" ./config.h)
      (named "config-common.h" ../gcc4/config.h)
      (named "auto-host.h" ./config.h)
      (named "bconfig.h" ./config.h)
      (named "tconfig.h" ./config.h)
      (text "gstdint.h" "#include <libc.h>\n")
      (text "localedir.h" "")
      (text "specs.h" "#include \"cp/lang-specs.h\"\n")
      (text "gcov-iov.h" "#define GCOV_VERSION ((gcov_unsigned_t)0x3530352a)\n")
      (text "bversion.h" ''
        #define BUILDING_GCC_MAJOR 5
        #define BUILDING_GCC_MINOR 5
        #define BUILDING_GCC_PATCHLEVEL 0
        #define BUILDING_GCC_VERSION (BUILDING_GCC_MAJOR * 1000 + BUILDING_GCC_MINOR)
      '')
      (text "plugin-version.h" "static struct plugin_gcc_version gcc_version;\n")
      (text "configargs.h" ''
        static const char configuration_arguments[] = "";
        static const char thread_model[] = "single";
        static const struct { const char *name, *value; } configure_default_options[] = { { "cpu", "generic" }, { "arch", "x86-64" } };
      '')
      (text "all-tree.def" ''
        #include "tree.def"
        END_OF_BASE_TREE_CODES
        #include "c-family/c-common.def"
        #include "ada/gcc-interface/ada-tree.def"
        #include "cp/cp-tree.def"
        #include "java/java-tree.def"
        #include "objc/objc-tree.def"
      '')
      (text "tm.h" ''
        #ifndef GCC_TM_H
        #define GCC_TM_H
        #define LIBC_GLIBC 1
        #define LIBC_UCLIBC 2
        #define LIBC_BIONIC 3
        #define DEFAULT_LIBC LIBC_GLIBC
        #define ANDROID_DEFAULT 0
        #ifdef IN_GCC
        ${includes (["options" "insn-constants"]
          ++ map (h: "config/${h}") ["vxworks-dummy" "i386/biarch64" "i386/i386" "i386/unix" "i386/att" "dbxelf" "elfos" "gnu-user" "glibc-stdint" "i386/x86-64" "i386/gnu-user-common" "i386/gnu-user64" "linux" "linux-android" "i386/linux-common" "i386/linux64" "initfini-array"])}
        #ifndef GENERATOR_FILE
        ${includes ["insn-flags" "insn-modes"]}
        #elif !defined BITS_PER_UNIT
        #include "machmode.h"
        #endif
        #endif
        #include "defaults.h"
        #endif
      '')
      (text "tm_p.h" (includes ["config/i386/i386-protos" "config/linux-protos" "tm-preds"]))
    ];
    known = tree "headers-known" [
      (named "." headers.fixed)
      (generated "options.h" (opt "opth"))
      (generated "pass-instances.def" [kit.awk "-f" "${gcc}/gen-pass-instances.awk" "${gcc}/passes.def"])
      (generated "i386-builtin-types.inc" [kit.awk "-f" "${gcc}/config/i386/i386-builtin-types.awk" "${gcc}/config/i386/i386-builtin-types.def"])
    ];
    constant = tree "headers-constant" [
      (named "." headers.known)
      (generated "insn-constants.h" ([(maker headers.known "genconstants" ["read-md" "errors"])] ++ machine))
    ];
    types = left "gtype" source [
      (maker headers.constant "gengtype" ["errors" "gengtype-lex" "gengtype-parse" "gengtype-state" "version"])
      "-S"
      gcc
      "-I"
      (kit.written "gtyp-input.list" (let
        list = map (f: "${gcc}/${f}\n");
      in
        builtins.concatStringsSep "" (["${headers.constant}/options.h\n"] ++ list files.types ++ ["[c]\n"] ++ list files.typesC ++ ["[cp]\n"] ++ list files.typesCxx)))
    ];
    early = tree "headers-early" [
      (named "." headers.constant)
      (named "." headers.types)
      (generated "genrtl.h" [(first "gengenrtl")])
      (generated "tree-check.h" [(maker headers.constant "gencheck" [])])
      (generated "insn-modes.h" [(first "genmodes") "-h"])
      (generated "target-hooks-def.h" (hooks "Target Hook"))
      (generated "common/common-target-hooks-def.h" (hooks "Common Target Hook"))
      (generated "c-family/c-target-hooks-def.h" (hooks "C Target Hook"))
    ];
    matching = tree "headers-matching" [
      (named "." headers.early)
      (generated "tm-preds.h" ([(rtl headers.early "genpreds") "-h"] ++ machine))
      (generated "tm-constrs.h" ([(rtl headers.early "genpreds") "-c"] ++ machine))
    ];
    all = tree "headers" ([
        (named "." headers.matching)
        (named "insn-opinit.h" "${opinit}/insn-opinit.h")
      ]
      ++ map (k: generated "insn-${k}.h" (insn k)) ["flags" "attr" "attr-common" "codes" "config"]);
  };

  conditions = printed "insn-conditions.md" [
    (program "gencondmd" [(part headers.matching (printed "gencondmd.c" ([(rtl headers.early "genconditions")] ++ machine)))])
  ];
  opinit = left "opinit" source (insn "opinit" ++ ["-hinsn-opinit.h" "-cinsn-opinit.c"]);
  attrtab = left "attrtab" source (insn "attrtab" ++ ["-Ainsn-attrtab.c" "-Dinsn-dfatab.c" "-Linsn-latencytab.c"]);
  match = kind:
    printed "${kind}-match.c" [
      (kit.program "genmatch" (parts headers.early ["genmatch" "errors" "vec" "hash-table"] ++ cpp ++ iberty ++ runtime))
      "--${kind}"
      "${gcc}/match.pd"
    ];

  written =
    [
      "${headers.types}/gtype-desc.c"
      "${opinit}/insn-opinit.c"
      "${attrtab}/insn-attrtab.c"
      "${attrtab}/insn-dfatab.c"
      "${attrtab}/insn-latencytab.c"
      (match "gimple")
      (match "generic")
      (printed "options.c" (opt "optc"))
      (printed "options-save.c" (opt "optc-save"))
      (printed "insn-modes.c" [(first "genmodes")])
      (printed "insn-enums.c" ([(md "genenums")] ++ machine))
      (printed "insn-preds.c" ([(rtl headers.early "genpreds")] ++ machine))
    ]
    ++ map (k: printed "insn-${k}.c" (insn k)) ["automata" "emit" "extract" "output" "peep" "recog"];

  # ---- and the compiler

  ours = map (f: objectxx headers.all "${gcc}/${f}.c");
  common =
    map (objectxx headers.all) (written ++ [./absent.c "${gcc}/wide-int.cc" "${gcc}/wide-int-print.cc"])
    ++ ours (files.back ++ files.front)
    ++ cpp
    ++ c "libdecnumber" files.decimal
    ++ c "zlib" files.zlib
    ++ [
      (object ["-I${./maths}"] ./maths/maths.c)
      (object [] (toFile "checksum.c" "const unsigned char executable_checksum[16] = { 0 };\n"))
    ];
in {
  inherit source headers;
  cc1 = program "cc1" (common ++ ours files.c);
  cc1plus = program "cc1plus" (common ++ ours files.cxx);
}
