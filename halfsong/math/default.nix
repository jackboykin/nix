# GMP, MPFR and MPC: what GCC 16 works out numbers with while it compiles. In plain C,
# and only the files it ends up using.
kit: let
  inherit (kit) awk generated named object printed text tree;
  files = import ./files.nix;
  fetch = url: sha256:
    fetchTarball {
      inherit sha256;
      url = "https://ftpmirror.gnu.org/gnu/${url}";
    };
  gmp = fetch "gmp/gmp-6.3.0.tar.xz" "sha256-nF3xoBP+lLYF8J3Ph791wff0SjhpeRSCB82qLolvg80=";
  mpfr = fetch "mpfr/mpfr-4.2.2.tar.xz" "sha256-pN2M08L5zUTEBC6X753qGVlfBSp118jFWGbGA6mwYzA=";
  mpc = fetch "mpc/mpc-1.3.1.tar.gz" "sha256-U4KmHWBqm/BZdJT44QXQxzu2v/C3oS6VSwPI5ZVX1Kw=";

  config = tree "gmp-config" [
    (named "config.h" ./gmp-config.h)
    (named "gmp-mparam.h" "${gmp}/mpn/generic/gmp-mparam.h")
    (generated "gmp.h" [
      awk
      ''
        /@HAVE_HOST_CPU_FAMILY_power(pc)?@|@GMP_NAIL_BITS@|@LIBGMP_DLL@/ { sub("@.*@", "0") }
        /@GMP_LIMB_BITS@/ { sub("@.*@", "64") }
        /@DEFN_LONG_LONG_LIMB@/ { next }
        /@(CC|CFLAGS)@/ { sub("@.*@", "") }
        { print }
      ''
      "${gmp}/gmp-h.in"
    ])
  ];
  # its tables come from small programs, which have a smaller GMP inside
  maker = name: kit.program name [(object ["-I${config}" "-I${gmp}" "-I${gmp}/mini-gmp"] "${gmp}/${name}.c")];
  gen = name: args: [(maker name)] ++ args;
  tables = tree "gmp-tables" [
    (named "." config)
    (generated "fac_table.h" (gen "gen-fac" ["64" "0"]))
    (generated "fib_table.h" (gen "gen-fib" ["header" "64" "0"]))
    (generated "sieve_table.h" (gen "gen-sieve" ["64"]))
    (generated "mp_bases.h" (gen "gen-bases" ["header" "64" "0"]))
    (generated "trialdivtab.h" (gen "gen-trialdivtab" ["64" "8000"]))
    (generated "perfsqr.h" (gen "gen-psqr" ["64" "0"]))
    (generated "jacobitab.h" (gen "gen-jacobitab" []))
  ];

  # some files are several functions, and are told which by a name
  within = f: ["-D__GMP_WITHIN_GMP" "-DOPERATION_${baseNameOf f}" "-I${tables}" "-I${gmp}" "-I${gmp}/${dirOf f}"];
  mpcConfig = tree "mpc-config" [(text "config.h" "#define HAVE_INTTYPES_H 1\n#define HAVE_STDINT_H 1\n#define HAVE_LOCALE_H 1\n#define HAVE_LOCALECONV 1\n#define HAVE_SETLOCALE 1\n#define HAVE_UNISTD_H 1\n")];
  mpfrFlags =
    map (d: "-D${d}=1") [
      "HAVE_STDIO_H" "HAVE_INTTYPES_H" "HAVE_STDINT_H" "HAVE_LITTLE_ENDIAN" "HAVE_LOCALE_H" "HAVE_STDARG" "HAVE_STRUCT_LCONV_DECIMAL_POINT"
      "HAVE_STRUCT_LCONV_THOUSANDS_SEP" "HAVE_ALLOCA_H" "HAVE_ALLOCA" "HAVE_UINTPTR_T" "HAVE_VA_COPY" "HAVE_SETLOCALE" "HAVE_LONG_LONG"
      "HAVE_INTMAX_T" "MPFR_HAVE_INTMAX_MAX" "MPFR_HAVE_NORETURN" "MPFR_HAVE_BUILTIN_UNREACHABLE" "HAVE_DOUBLE_IEEE_LITTLE_ENDIAN"
      "HAVE_LDOUBLE_IEEE_EXT_LITTLE" "HAVE_ATTRIBUTE_MODE" "MPFR_LONG_WITHIN_LIMB" "MPFR_INTMAX_WITHIN_LIMB" "HAVE___GMPN_SBPI1_DIVAPPR_Q"
    ]
    ++ ["-I${mpfrConfig}" "-I${mpfr}/src" "-I${config}"];
  mpfrConfig = tree "mpfr-config" [(named "mparam.h" "${mpfr}/src/mparam_h.in")];
in {
  headers = tree "maths-headers" [
    (named "gmp.h" "${config}/gmp.h")
    (named "mpfr.h" "${mpfr}/src/mpfr.h")
    (named "mpc.h" "${mpc}/src/mpc.h")
  ];
  objects =
    map (f: object (within f) "${gmp}/${f}.c") files.gmp
    ++ [(object (within "mpn/generic/popcount") "${gmp}/mpn/generic/popham.c")]
    ++ [(object (within "mpn/mp_bases") (printed "mp_bases.c" (gen "gen-bases" ["table" "64" "0"])))]
    ++ map (f: object mpfrFlags "${mpfr}/src/${f}.c") files.mpfr
    ++ map (f: object ["-DHAVE_CONFIG_H" "-I${mpcConfig}" "-I${mpc}/src" "-I${mpfr}/src" "-I${config}"] "${mpc}/src/${f}.c") files.mpc;
}
