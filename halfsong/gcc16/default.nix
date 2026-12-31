# GCC 16: the compiler of today, compiled by our GCC 5.5.
{
  kit,
  cxx, # like kit.compile, for C++
  stdcxx,
  math,
}: let
  inherit (kit) generated include includes left named object printed text toFile tree;
  inherit (builtins) concatLists concatStringsSep genList;

  source = fetchTarball {
    url = "https://ftpmirror.gnu.org/gnu/gcc/gcc-16.2.0/gcc-16.2.0.tar.xz";
    sha256 = "sha256-kt4s2fmFCANghPvJZJtvc05U73Uh5TQ7ftYgrUhHvaI=";
  };
  gcc = "${source}/gcc";
  files = import ./files.nix;

  # ---- how things are compiled

  runtime =
    [(object [] ../libc/runtime.c)]
    ++ map (f: kit.objectBy cxx (plus ++ ["-I${stdcxx.source}/libstdc++-v3/src/c++98"]) "${stdcxx.source}/libstdc++-v3/src/${f}.cc") ["c++98/tree" "c++98/list"]
    ++ [(object [] ./thrown.c)];
  program = name: objects: kit.program name (objects ++ iberty ++ runtime);
  dirs = map (d: "-I${d}");
  plus = ["-std=gnu++14" "-fno-exceptions" "-fno-rtti" "-nostdinc" "-nostdinc++" "-I${stdcxx.headers}"];
  flags = headers:
    ["-DHAVE_CONFIG_H" "-DIN_GCC" "-DBASEVER=\"16.2.0\"" "-DDATESTAMP=\"\"" "-DDEVPHASE=\"\"" "-DREVISION=\"\"" "-DPKGVERSION=\"(GCC) \"" "-DBUGURL=\"<https://gcc.gnu.org/bugs/>\"" "-DCODY_NETWORKING=0"]
    ++ plus
    ++ dirs [headers gcc "${gcc}/c" "${gcc}/cp" "${gcc}/c-family" "${source}/include" "${source}/libcpp/include" "${source}/libcody" "${source}/libdecnumber" "${source}/libdecnumber/bid" "${source}/zlib" "${source}/libbacktrace" math.headers];
  plain = ["-DHAVE_CONFIG_H"] ++ dirs ["${headers.fixed}" "${source}/libcpp" "${source}/libcpp/include" "${source}/include" "${source}/libdecnumber" "${source}/libdecnumber/bid" "${source}/libiberty"];
  c = dir: map (f: object plain "${source}/${dir}/${f}.c");
  iberty = c "libiberty" files.iberty;
  cpp = map (f: kit.objectBy cxx (plus ++ plain) "${source}/libcpp/${f}.cc") files.cpp;
  cody = map (f: kit.objectBy cxx (plus ++ plain ++ ["-DCODY_NETWORKING=0" "-DPACKAGE_URL=\"\"" "-DBUGURL=\"\"" "-DPACKAGE_STRING=\"\"" "-DSRCDIR=\"\""]) "${source}/libcody/${f}.cc") files.cody;

  part = headers: kit.objectBy cxx (["-DGENERATOR_FILE"] ++ flags headers);
  parts = headers: map (p: part headers "${gcc}/${p}.cc");
  maker = headers: name: with': program name (parts headers ([name] ++ with'));

  # ---- headers, in the order they come to be

  opt = kind: names: [kit.awk "-f" "${gcc}/opt-functions.awk" "-f" "${gcc}/opt-read.awk" "-f" "${gcc}/${kind}-gen.awk" "-v" "header_name=config.h system.h coretypes.h ${names}tm.h" options];
  options = printed "options.list" ([kit.awk "-f" "${gcc}/opt-gather.awk"]
    ++ concatLists (map (end: map (f: "${gcc}/${f}.${end}") ["lto/lang" "c-family/c" "common" "params" "analyzer/analyzer" "config/fused-madd" "config/i386/i386" "config/gnu-user" "config/linux" "config/linux-android"]) ["opt" "opt.urls"]));

  genmodes = maker headers.known "genmodes" ["errors"];
  first = name: maker headers.constant name ["errors"];
  tables = name: extra: maker headers.typed name (["errors" "hash-table" "vec" "ggc-none" "sort"] ++ extra);
  rtl = headers: name: extra:
    program name (parts headers ([name "rtl" "read-rtl" "ggc-none" "vec" "gensupport" "print-rtl" "hash-table" "sort" "read-md" "errors"] ++ extra)
      ++ [(part headers (printed "min-insn-modes.cc" [genmodes "-m"]))]);
  machine = ["${gcc}/common.md" "${gcc}/config/i386/i386.md"];
  insn = kind: [(rtl headers.early "gen${kind}" [])] ++ machine ++ [conditions];
  # what is too much for one file comes in ten
  ten = name: genList (i: "${name}-${toString (i + 1)}.cc") 10;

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
      (text "bversion.h" ''
        #define BUILDING_GCC_MAJOR 16
        #define BUILDING_GCC_MINOR 2
        #define BUILDING_GCC_PATCHLEVEL 0
        #define BUILDING_GCC_VERSION (BUILDING_GCC_MAJOR * 1000 + BUILDING_GCC_MINOR)
      '')
      (text "plugin-version.h" "static struct plugin_gcc_version gcc_version;\n")
      (text "omp-device-properties.h" ''
        const char omp_offload_device_kind[] = "";
        const char omp_offload_device_arch[] = "";
        const char omp_offload_device_isa[] = "";
      '')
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
        #include "c/c-tree.def"
        #include "cp/cp-tree.def"
        #include "d/d-tree.def"
        #include "m2/m2-tree.def"
        #include "objc/objc-tree.def"
      '')
      (text "tm.h" ''
        #ifndef GCC_TM_H
        #define GCC_TM_H
        #define LIBC_GLIBC 1
        #define LIBC_UCLIBC 2
        #define LIBC_BIONIC 3
        #define LIBC_MUSL 4
        #define DEFAULT_LIBC LIBC_GLIBC
        #define ANDROID_DEFAULT 0
        #define HEAP_TRAMPOLINES_INIT 0
        #ifdef IN_GCC
        ${includes (["options" "insn-constants"]
          ++ map (h: "config/${h}") ["vxworks-dummy" "i386/biarch64" "i386/i386" "i386/unix" "i386/att" "elfos" "gnu-user" "glibc-stdint" "i386/x86-64" "i386/gnu-user-common" "i386/gnu-user64" "linux" "linux-android" "i386/linux-common" "i386/linux64" "initfini-array"])}
        #ifndef GENERATOR_FILE
        ${includes ["insn-flags" "insn-modes"]}
        #endif
        #endif
        #include "defaults.h"
        #endif
      '')
      (text "tm_p.h" (includes ["config/i386/i386-protos" "config/linux-protos" "tm-preds"]))
    ];
    known = tree "headers-known" [
      (named "." headers.fixed)
      (generated "options.h" (opt "opth" ""))
      (generated "pass-instances.def" [kit.awk "-f" "${gcc}/gen-pass-instances.awk" "${gcc}/passes.def" "${gcc}/config/i386/i386-passes.def"])
      (generated "i386-builtin-types.inc" [kit.awk "-f" "${gcc}/config/i386/i386-builtin-types.awk" "${gcc}/config/i386/i386-builtin-types.def"])
      (generated "version.h" [(program "genversion" (parts headers.fixed ["genversion"]))])
    ];
    modes = tree "headers-modes" [
      (named "." headers.known)
      (generated "insn-modes.h" [genmodes "-h"])
      (generated "insn-modes-inline.h" [genmodes "-i"])
    ];
    constant = tree "headers-constant" [
      (named "." headers.modes)
      (generated "insn-constants.h" ([(maker headers.modes "genconstants" ["read-md" "errors"])] ++ machine))
    ];
    types = left "gtype" source [
      (maker headers.constant "gengtype" ["errors" "gengtype-lex" "gengtype-parse" "gengtype-state"])
      "-S"
      gcc
      "-I"
      (kit.written "gtyp-input.list" (let
        list = map (f: (if f == "options.h" then "${headers.constant}/options.h" else "${gcc}/${f}") + "\n");
      in
        concatStringsSep "" (list files.types ++ ["[c]\n"] ++ list files.typesC ++ ["[cp]\n"] ++ list files.typesCxx)))
    ];
    typed = tree "headers-typed" [
      (named "." headers.constant)
      (named "." headers.types)
    ];
    early = tree "headers-early" ([
        (named "." headers.typed)
        (generated "genrtl.h" [(first "gengenrtl")])
        (generated "tree-check.h" [(maker headers.constant "gencheck" [])])
        (generated "case-cfn-macros.h" [(tables "gencfn-macros" []) "-c"])
      ]
      ++ map (h: generated h.name [(first "genhooks") h.kind]) [
        { name = "target-hooks-def.h"; kind = "Target Hook"; }
        { name = "common/common-target-hooks-def.h"; kind = "Common Target Hook"; }
        { name = "c-family/c-target-hooks-def.h"; kind = "C Target Hook"; }
      ]);
    matching = tree "headers-matching" [
      (named "." headers.early)
      (generated "tm-preds.h" ([(rtl headers.early "genpreds" []) "-h"] ++ machine))
      (generated "tm-constrs.h" ([(rtl headers.early "genpreds" []) "-c"] ++ machine))
    ];
    all = tree "headers" ([
        (named "." headers.matching)
        (named "insn-opinit.h" "${opinit}/insn-opinit.h")
        (named "insn-recog.h" "${recog}/insn-recog.h")
        (named "gimple-match-auto.h" "${match "gimple"}/gimple-match-auto.h")
        (named "generic-match-auto.h" "${match "generic"}/generic-match-auto.h")
      ]
      ++ map (k: generated "insn-${k}.h" (insn k)) ["flags" "attr" "attr-common" "codes" "config" "target-def"]);
  };

  conditions = printed "insn-conditions.md" [
    (program "gencondmd" ([(part headers.matching (printed "gencondmd.cc" ([(rtl headers.early "genconditions" [])] ++ machine)))] ++ parts headers.matching ["errors"]))
  ];
  opinit = left "opinit" source (insn "opinit" ++ ["-hinsn-opinit.h" "-cinsn-opinit.cc"]);
  attrtab = left "attrtab" source (insn "attrtab" ++ ["-Ainsn-attrtab.cc" "-Dinsn-dfatab.cc" "-Linsn-latencytab.cc"]);
  emit = left "emit" source (insn "emit" ++ map (f: "-O${f}") (ten "insn-emit"));
  recog = left "recog" source ([(rtl headers.early "genrecog" ["inchash"])] ++ machine ++ [conditions "-Hinsn-recog.h"] ++ map (f: "-O${f}") (ten "insn-recog"));
  match = kind:
    left "${kind}-match" source ([
        "-with"
        "cfn-operators.pd"
        (printed "cfn-operators.pd" [(tables "gencfn-macros" []) "-o"])
        (kit.program "genmatch" (parts headers.early ["genmatch" "errors" "vec" "hash-table" "sort"] ++ cpp ++ iberty ++ runtime))
        "--${kind}"
        "--header=${kind}-match-auto.h"
        "--include=${kind}-match-auto.h"
        "${gcc}/match.pd"
      ]
      ++ ten "${kind}-match");

  written =
    ["${headers.types}/gtype-desc.cc" "${opinit}/insn-opinit.cc" "${attrtab}/insn-attrtab.cc" "${attrtab}/insn-dfatab.cc" "${attrtab}/insn-latencytab.cc"]
    ++ map (f: "${emit}/${f}") (ten "insn-emit")
    ++ map (f: "${recog}/${f}") (ten "insn-recog")
    ++ concatLists (map (k: map (f: "${match k}/${f}") (ten "${k}-match")) ["gimple" "generic"])
    ++ [
      (printed "options.cc" (opt "optc" "options.h "))
      (printed "options-save.cc" (opt "optc-save" ""))
      (printed "options-urls.cc" (opt "options-urls-cc" ""))
      (printed "insn-modes.cc" [genmodes])
      (printed "insn-enums.cc" ([(maker headers.constant "genenums" ["read-md" "errors"])] ++ machine))
      (printed "insn-preds.cc" ([(rtl headers.early "genpreds" [])] ++ machine))
    ]
    ++ map (k: printed "insn-${k}.cc" (insn k)) ["automata" "extract" "output" "peep"];

  # ---- and the compiler

  objectxx = kit.objectBy cxx (flags headers.all);
  ours = map (f: objectxx "${gcc}/${f}.cc");
  common =
    map objectxx written
    ++ ours files.back
    ++ cpp
    ++ cody
    ++ c "libdecnumber" files.decimal
    ++ c "zlib" files.zlib
    ++ math.objects
    ++ [
      (object ["-I${headers.fixed}" "-I${source}/libbacktrace"] ./absent.c)
      (object [] (toFile "checksum.c" "const unsigned char executable_checksum[16] = { 0 };\n"))
    ];
in {
  inherit source headers;
  cc1 = program "cc1" (common ++ ours files.c);
  cc1plus = program "cc1plus" (common ++ ours files.cxx);
}
