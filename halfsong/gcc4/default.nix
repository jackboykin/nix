# GCC 4.2.4: written in C, needs no other library, and its C++ is enough for GCC 5.5. Nix is
# its make: every file is compiled on its own, by the programs of ../default.nix.
kit: let
  inherit (kit) concatStringsSep generated include includes left named object printed program text toFile tree;

  source = fetchTarball {
    url = "https://ftpmirror.gnu.org/gnu/gcc/gcc-4.2.4/gcc-4.2.4.tar.bz2";
    sha256 = "sha256-ymlkeX/2ljARFd8jeYLjHePkiwf588+G9RLJsuFPIuM=";
  };
  gcc = "${source}/gcc";
  # ---- headers that configure writes

  fixed = tree "headers-fixed" [
    (named "config.h" ./config.h)
    (named "auto-host.h" ./config.h)
    (named "bconfig.h" ./config.h)
    (named "tconfig.h" ./config.h)
    (text "gstdint.h" "#include <libc.h>\n")
    (text "localedir.h" "")
    (text "gencheck.h" "#include \"cp/cp-tree.def\"\n")
    (text "specs.h" "#include \"cp/lang-specs.h\"\n")
    (text "gcov-iov.h" "#define GCOV_VERSION ((gcov_unsigned_t)0x3430322a)\n")
    (named "multilib.h" ./multilib.h)
    (text "configargs.h" ''
      static const char configuration_arguments[] = "";
      static const char thread_model[] = "single";
      static const struct { const char *name, *value; } configure_default_options[] = { { "cpu", "generic" } };
    '')
    (text "tm.h" ''
      #ifndef GCC_TM_H
      #define GCC_TM_H
      #define UCLIBC_DEFAULT 0
      #ifdef IN_GCC
      ${includes (["options"]
        ++ map (h: "config/${h}") ["i386/biarch64" "i386/i386" "i386/unix" "i386/att" "dbxelf" "elfos" "svr4" "linux" "i386/x86-64" "i386/linux64"]
        ++ ["defaults"])}
      #ifndef GENERATOR_FILE
      ${includes ["insn-constants" "insn-flags"]}
      #endif
      #endif
      #endif
    '')
    (text "tm_p.h" (includes ["config/i386/i386-protos" "tm-preds"]))
  ];

  # ---- the parts that GCC's own programs write

  flags = headers:
    ["-DHAVE_CONFIG_H" "-DIN_GCC" "-DBASEVER=\"4.2.4\"" "-DDATESTAMP=\"\"" "-DDEVPHASE=\"\""]
    ++ map (d: "-I${d}") [headers gcc "${gcc}/cp" "${gcc}/config" "${source}/include" "${source}/libcpp/include" "${source}/libdecnumber"];
  part = headers: file: object (["-DGENERATOR_FILE"] ++ flags headers) file;
  maker = headers: parts: name: program name (map (p: part headers "${gcc}/${p}.c") ([name] ++ parts) ++ iberty);

  options = printed "options.list" ([kit.awk "-f" "${gcc}/opt-gather.awk"]
    ++ map (f: "${gcc}/${f}.opt") ["c" "common" "config/i386/i386" "config/linux"]);
  opt = kind: [kit.awk "-f" "${gcc}/opt-functions.awk" "-f" "${gcc}/${kind}-gen.awk" "-v" "header_name=config.h system.h coretypes.h tm.h" options];
  known = tree "headers-known" [
    (named "." fixed)
    (generated "options.h" (opt "opth"))
  ];
  first = maker known ["errors"];
  types = left "gtype" source [
    (program "gengtype" ([(object (["-DGENERATOR_FILE" "-I${typeFiles}"] ++ flags known) "${gcc}/gengtype.c")]
      ++ map (p: part known "${gcc}/${p}.c") ["gengtype-lex" "gengtype-yacc" "errors"]
      ++ iberty))
  ];
  typeFiles = tree "gtyp-gen" [
    (named "gtyp-gen.h" (toFile "gtyp-gen.h" (let
      list = name: files: "static const char *const ${name}[] = { ${concatStringsSep "" (map (f: "\"${f}\", ") files)}NULL };\n";
      at = map (f: "${gcc}/${f}");
    in
      "static const char *const srcdir = \"${gcc}\";\n"
      + list "lang_files" (at (files.typesCxx ++ files.typesC))
      + list "langs_for_lang_files" (map (_: "cp") files.typesCxx ++ map (_: "c") files.typesC)
      + list "all_files" (at (files.types ++ files.typesCxx ++ files.typesC))
      + list "lang_dir_names" ["c" "cp"])))
  ];

  early = tree "headers-early" [
    (named "." known)
    (named "." types)
    (generated "genrtl.h" [(first "gengenrtl") "-h"])
    (generated "tree-check.h" [(maker known [] "gencheck")])
    (generated "insn-modes.h" [(first "genmodes") "-h"])
  ];

  rtl = maker' early;
  maker' = headers: name:
    program name (map (p: part headers p) (
        ["${gcc}/${name}.c" (printed "min-insn-modes.c" [(first "genmodes") "-m"])]
        ++ map (p: "${gcc}/${p}.c") ["rtl" "read-rtl" "ggc-none" "vec" "gensupport" "print-rtl" "errors"]
      )
      ++ iberty);
  machine = "${gcc}/config/i386/i386.md";
  before = name: options: [(rtl name)] ++ options ++ [machine];

  matching = tree "headers-matching" [
    (named "." early)
    (generated "insn-constants.h" (before "genconstants" []))
    (generated "tm-preds.h" (before "genpreds" ["-h"]))
    (generated "tm-constrs.h" (before "genpreds" ["-c"]))
  ];
  conditions = printed "insn-conditions.md" [
    (program "gencondmd" ([(part matching (printed "gencondmd.c" (before "genconditions" [])))] ++ iberty))
  ];
  insn = kind: [(rtl "gen${kind}") machine conditions];

  headers = tree "headers" ([(named "." matching)]
    ++ map (k: generated "insn-${k}.h" (insn k)) ["flags" "config" "codes" "attr"]);

  written =
    [
      "${types}/gtype-desc.c"
      (printed "options.c" (opt "optc"))
      (printed "genrtl.c" [(first "gengenrtl")])
      (printed "insn-modes.c" [(first "genmodes")])
      (printed "insn-preds.c" (before "genpreds" []))
    ]
    ++ map (k: printed "insn-${k}.c" (insn k)) ["emit" "extract" "opinit" "output" "peep" "recog" "automata" "attrtab"];

  # ---- and the compiler

  files = import ./files.nix;
  plain = dir: map (f: object ["-DHAVE_CONFIG_H" "-I${fixed}" "-I${source}/libcpp" "-I${source}/libcpp/include" "-I${source}/include" "-I${source}/libdecnumber"] "${source}/${dir}/${f}.c");
  iberty = plain "libiberty" files.iberty;
  ours = map (f: object (flags headers) "${gcc}/${f}.c");
  common =
    map (object (flags headers)) written
    ++ ours (files.back ++ files.front)
    ++ plain "libcpp" files.cpp
    ++ plain "libdecnumber" files.decimal
    ++ iberty
    ++ [(object [] (toFile "checksum.c" "const unsigned char executable_checksum[16] = { 0 };\n"))];
in {
  inherit source headers types early matching;
  cc1 = program "cc1" (common ++ ours files.c);
  cc1plus = program "cc1plus" (common ++ ours (map (f: "cp/${f}") files.cxx));
}
