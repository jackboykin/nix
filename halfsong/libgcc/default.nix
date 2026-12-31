# libgcc: what GCC calls for when the machine cannot do something in one go, and what finds
# the way out of a function when something is thrown. Decimal numbers are not here.
{
  kit,
  gcc16,
  include,
  libc, # its headers, and the kernel's
  libraries, # what the shared one needs, once it is there
}: let
  inherit (kit) named printed run text tree;
  inherit (builtins) concatMap filter isString replaceStrings split;
  source = "${gcc16.source}/libgcc";
  words = s: filter (w: isString w && w != "") (split "[ \n]+" s);

  # by libgcc2.c, one at a time
  simple = words ''
    muldi3 negdi2 lshrdi3 ashldi3 ashrdi3 cmpdi2 ucmpdi2 clear_cache trampoline _main absvsi2 absvdi2 addvsi3 addvdi3 subvsi3 subvdi3
    mulvsi3 mulvdi3 negvsi2 negvdi2 ctors ffssi2 ffsdi2 clz clzsi2 clzdi2 ctzsi2 ctzdi2 popcount_tab popcountsi2 popcountdi2 paritysi2
    paritydi2 powisf2 powidf2 powixf2 mulsc3 muldc3 mulxc3 divsc3 divdc3 divxc3 bswapsi2 bswapdi2 clrsbsi2 clrsbdi2 fixunssfsi
    fixunsdfsi fixunsxfsi fixsfdi fixdfdi fixxfdi fixunssfdi fixunsdfdi fixunsxfdi floatdisf floatdidf floatdixf floatundisf
    floatundidf floatundixf eprintf _gcc_bcmp mulbitint3 divmodbitint4'';
  divide = words "divdi3 moddi3 divmoddi4 udivdi3 umoddi3 udivmoddi4 udiv_w_sdiv";
  # numbers the machine has no instructions for: 128, 16 bits, and those that are only stored
  floats = words ''
    addtf3 divtf3 multf3 negtf2 subtf3 unordtf2 fixtfsi fixunstfsi floatsitf floatunsitf fixtfdi fixunstfdi floatditf floatunditf
    fixtfti fixunstfti floattitf floatuntitf extendsfdf2 truncdfsf2 extendsftf2 extenddftf2 extendxftf2 extendhftf2 extendhfsf2 extendhfdf2 extendhfxf2
    extendbfsf2 trunctfsf2 trunctfdf2 trunctfxf2 trunctfhf2 truncxfhf2 truncdfhf2 truncsfhf2 trunctfbf2 truncxfbf2 truncdfbf2
    truncsfbf2 trunchfbf2 eqhf2 fixhfti fixunshfti floattihf floatuntihf floattibf floatuntibf fixtfbitint floatbitinttf fixsfbitint
    fixdfbitint fixxfbitint floatbitintsf floatbitintdf floatbitintxf floatbitinthf floatbitintbf'';
  here = words "64/eqtf2 64/getf2 64/letf2 64/_multc3 64/_divtc3 64/_powitf2 _mulhc3 _divhc3 cpuinfo sfp-exceptions";
  unwind = words "unwind-dw2 unwind-dw2-fde-dip unwind-sjlj unwind-c emutls config/i386/heap-trampoline";

  headers = tree "libgcc-config" [
    (text "tconfig.h" ''
      #include "auto-host.h"
      #include "ansidecl.h"
      #define USED_FOR_TARGET
    '')
    # of what GCC knows of the assembler and linker, what matters here
    (text "auto-host.h" ''
      #ifndef LIBGCC_HOST
      #define LIBGCC_HOST
      #define HAVE_LD_EH_FRAME_HDR 1
      #define HAVE_LD_RO_RW_SECTION_MIXING 1
      #define HAVE_INITFINI_ARRAY_SUPPORT 1
      #define HAVE_GAS_HIDDEN 1
      #define HAVE_GAS_WEAK 1
      #define HAVE_COMDAT_GROUP 1
      #define HAVE_GNU_INDIRECT_FUNCTION 1
      #endif
    '')
    (named "auto-target.h" ./config.h)
    (text "libgcc_tm.h" "#include \"config/i386/value-unwind.h\"\n#include \"config/i386/elf-lib.h\"\n")
    (named "sfp-machine.h" "${source}/config/i386/sfp-machine.h")
    (named "md-unwind-support.h" "${source}/config/i386/linux-unwind.h")
    (named "md-unwind-def.h" "${source}/config/no-unwind.h")
    (named "gthr-default.h" "${source}/gthr-posix.h")
  ];
  flags =
    ["-O2" "-fPIC" "-fno-omit-frame-pointer" "-mno-omit-leaf-frame-pointer" "-mlong-double-80" "-fbuilding-libgcc" "-DIN_GCC" "-DGENERATOR_FILE" "-DIN_LIBGCC2" "-DUSE_ELF_SYMVER" "-DHAVE_CC_TLS" "-DUSE_TLS" "-nostdinc" "-fmacro-prefix-map=${gcc16.source}/="]
    ++ map (d: "-I${d}") [headers "${gcc16.headers.constant}" source "${source}/soft-fp" "${gcc16.source}/gcc" "${gcc16.source}/include"]
    ++ concatMap (d: ["-isystem" d]) ([include] ++ libc);

  made = how: name: more: file: run "${replaceStrings ["/"] ["-"] name}.o" kit.as [(kit.compile "${replaceStrings ["/"] ["-"] name}.s" (flags ++ how ++ more) file)];
  throws = ["-fexceptions" "-fnon-call-exceptions"];
  sums = how:
    map (n: made how "_${n}" ["-DL_${n}"] "${source}/libgcc2.c") simple
    ++ map (n: made how "_${n}" (["-DL_${n}"] ++ throws) "${source}/libgcc2.c") divide
    ++ map (n: made how n ["-msse2"] "${source}/soft-fp/${n}.c") floats
    ++ map (n: made how n ["-msse2"] "${source}/config/i386/${n}.c") here;
  ways = how:
    map (n: made how n ["-fexceptions"] "${source}/${n}.c") unwind
    ++ [(made how "enable-execute-stack" [] "${source}/enable-execute-stack-mprotect.c")];
  hidden = ["-fvisibility=hidden" "-DHIDE_EXPORTS"];
  # a library that is let go of runs its destructors then, not when the program ends and it is gone
  crt = name: more: made ["-DDEFAULT_USE_CXA_ATEXIT=1" "-fno-asynchronous-unwind-tables" "-fno-exceptions" "-fno-zero-initialized-in-bss" "-fno-toplevel-reorder" "-fno-tree-vectorize"] name more "${source}/crtstuff.c";

  versions = printed "libgcc.map" [kit.awk "-f" ./versions.awk
    (kit.compile "libgcc.ver" ["-E" "-lang-asm" "-I${source}" "-D__LIBGCC_VERSION__=16"] (printed "libgcc.ver.S" [kit.awk "-f" ./directives.awk "${source}/libgcc-std.ver.in" "${source}/config/i386/libgcc-glibc.ver"]))];
in rec {
  objects = sums hidden;
  crtbegin = crt "crtbeginS" ["-DCRT_BEGIN" "-DCRTSTUFFS_O"];
  crtend = crt "crtendS" ["-DCRT_END" "-DCRTSTUFFS_O"];
  libgcc = run "libgcc.a" kit.ar objects;
  libgcc_eh = run "libgcc_eh.a" kit.ar (ways hidden);
  libgcc_s = run "libgcc_s.so.1" kit.ld (["-shared" "-name" "libgcc_s.so.1" "-map" versions] ++ sums ["-DSHARED"] ++ ways ["-DSHARED"] ++ libraries);
}
