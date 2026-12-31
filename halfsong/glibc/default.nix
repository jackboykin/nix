# glibc: what every program stands on. A name in files.nix leads to the most particular file
# that has it, as glibc's makefiles have it; what is written for it beforehand is in gen.
{
  kit, # GCC 16, and our as and ld
  include, # what GCC itself says of the machine
  kernel, # its headers
  builtins', # what GCC calls for when the machine cannot do something in one go
}: let
  inherit (kit) generated left named printed run step text tree;
  inherit (builtins) attrNames attrValues concatLists concatMap concatStringsSep elem filter head isString listToAttrs mapAttrs match pathExists readDir readFile replaceStrings split stringLength substring toFile;

  source = fetchTree {
    type = "tarball";
    url = "https://ftpmirror.gnu.org/glibc/glibc-2.44.tar.xz";
    narHash = "sha256-LwgJyaPJ5D5taNAom+cjrdqgBSS3xzkh/sMfGivWjmo=";
  };
  files = import ./files.nix;
  words = s: filter (w: isString w && w != "") (split "[ \n]+" s);
  first = what: list:
    if list == []
    then throw "nobody has ${what}"
    else head list;
  scripts = "${source}/scripts";
  awk = script: args: [kit.awk] ++ args ++ ["-f" script];

  # ---- where things are, the more particular first

  sysdeps = map (d: "sysdeps/${d}") (words ''
    unix/sysv/linux/x86_64/64 x86_64/64/nptl unix/sysv/linux/x86_64 unix/sysv/linux/x86 x86/nptl unix/sysv/linux/wordsize-64
    x86_64/nptl unix/sysv/linux nptl pthread gnu unix/inet unix/sysv unix/x86_64 unix posix x86_64/64 x86_64/fpu/multiarch
    x86_64/fpu x86/fpu x86_64/multiarch x86_64 x86 ieee754/float128 ieee754/ldbl-96 ieee754/dbl-64 ieee754/flt-32 wordsize-64
    ieee754 generic'');
  listing = listToAttrs (map (name: {
    inherit name;
    value = readDir "${source}/${name}";
  }) (sysdeps ++ attrNames files.libc ++ ["elf" "nss/nss_files" "resolv/nss_dns"]));
  has = dir: name: (listing.${dir} or {}) ? ${name};
  among = dirs: names: let
    found = concatMap (dir: map (f: "${source}/${dir}/${f}") (filter (has dir) (concatMap (n: ["${n}.S" "${n}.c"]) names))) dirs;
  in
    if found == []
    then null
    else head found;

  includes = map (d: "-I${d}") (
    ["${source}/include"]
    ++ concatMap (d: (if has d "include" then ["${source}/${d}/include"] else []) ++ ["${source}/${d}"]) sysdeps
    ++ ["${source}" "${source}/libio"]);
  system = ["-nostdinc" "-isystem" include "-isystem" kernel];

  # ---- how things are compiled

  shared = gen: module: part:
    ["-I${gen}"] ++ includes ++ ["-I${source}/${part}"] ++ (if part == "math" then ["-I${source}/soft-fp"] else []) ++ system
    ++ ["-D_LIBC_REENTRANT" "-include" "${gen}/libc-modules.h" "-DMODULE_NAME=${module}" "-include" "${source}/include/libc-symbols.h" "-DPIC" "-DTOP_NAMESPACE=glibc"];
  c = ["-std=gnu11" "-fgnu89-inline" "-O2" "-fmerge-all-constants" "-frounding-math" "-ftrapping-math" "-fno-common" "-fno-omit-frame-pointer" "-mno-omit-leaf-frame-pointer" "-mtls-dialect=gnu2" "-fmacro-prefix-map=${source}/="];
  compile = gen: module: part: flags: file: kit.compile "${kit.title file}.s" (c ++ shared gen module part ++ flags) file;
  assembly = gen: module: part: flags: file: kit.compile "${kit.title file}.s" (["-E" "-lang-asm" "-DASSEMBLER"] ++ shared gen module part ++ flags) file;
  object = name: s: run "${name}.o" kit.as [s];

  # how each library is, and those files that are not like the others
  modules = let
    inside = ["-fPIC" "-DSHARED" "-fmath-errno" "-ftls-model=initial-exec"];
  in {
    libc = inside ++ paths;
    libm = ["-fPIC" "-DSHARED" "-fno-math-errno"];
    rtld = inside ++ ["-mno-mmx" "-DPREFIX=\"/usr\"" "-DSYSCONFDIR=\"/etc\"" "-DRTLD=\"/usr/lib/ld-linux-x86-64.so.2\""];
    nonshared = ["-fPIE" "-DLIBC_NONSHARED=1" "-fmath-errno" "-ftls-model=initial-exec"];
    other = ["-fPIC" "-DSHARED" "-fmath-errno"];
  };
  paths = [
    "-DLOCALE_ALIAS_PATH=\"/usr/share/locale\""
    "-DCOMPLOCALEDIR=\"/usr/lib/locale\""
    "-DLOCALEDIR=\"/usr/share/locale\""
    "-DNLSPATH=\"/usr/share/locale/%L/%N:/usr/share/locale/%L/LC_MESSAGES/%N:/usr/share/locale/%l/%N:/usr/share/locale/%l/LC_MESSAGES/%N:\""
    "-DTZDIR=\"/usr/share/zoneinfo\""
    "-DTZDEFAULT=\"/etc/localtime\""
    "-DTZDEFRULES=\"posixrules\""
    "-DGCONV_PATH=\"/usr/lib/gconv\""
    "-DGCONV_DIR=\"/usr/lib/gconv\""
    "-DGETCONF_DIR=\"/usr/libexec/getconf\""
    "-DLIBEXECDIR=\"/usr/libexec\""
    "-DLIBPTHREAD_VERSION=\"NPTL 2.44\""
    "-DUSE_TCACHE=1"
    "-DMORECORE_CLEARS=2"
  ];
  fatal = ["-DFATAL_PREPARE_INCLUDE=<fatal-prepare.h>"];
  special = {
    mcount = ["-mgeneral-regs-only" "-fno-omit-frame-pointer" "-fno-tree-loop-distribute-patterns"];
    backtrace = ["-fno-omit-frame-pointer"];
    rtld = ["-fno-tree-loop-distribute-patterns"];
    "assert" = fatal;
    assert-perr = fatal;
    e_sqrt = ["-ffp-contract=off"];
  } // listToAttrs (map (name: {
    inherit name;
    value = ["-fomit-frame-pointer"];
  }) (words "system pthread_self execl execle execlp execv execvp fexecve spawn spawni spawnp wordexp"));
  throws = mapAttrs (_: words) files.throws;
  locks = mapAttrs (_: words) files.locks;
  ending = end: name: match ".*${end}" name != null;
  flagsOf = part: name:
    special.${name} or []
    ++ (if elem part ["libio" "stdio-common" "wcsmbs"] || elem name (locks.${part} or []) then ["-D_IO_MTSAFE_IO"] else [])
    ++ (if elem name (throws.${part} or []) then ["-fexceptions"] else [])
    ++ (if ending "-fma" name then ["-mfma" "-mavx2"] else [])
    ++ (if ending "-fma4" name then ["-mfma4"] else [])
    ++ (if ending "-avx" name then ["-mavx"] else [])
    ++ (if ending "-sse4_1" name then ["-msse4.1"] else [])
    ++ (if ending "-sse4" name then ["-msse4"] else [])
    ++ (if match "[ms]_modf(|f|l|f128)" name != null then ["-fsignaling-nans"] else [])
    ++ (if match "s_u?fromfpx?(|f|l|f128)" name != null then ["-fno-fp-int-builtin-inexact"] else []);

  # the same for each kind of number, by a template
  kinds = [["f128" "float128"] ["f" "float"] ["l" "ldouble"] ["" "double"]];
  template = whole: let
    tail = if ending "_r" whole then "_r" else "";
    name = substring 0 (stringLength whole - stringLength tail) whole;
    fits = concatMap (k: let
      end = head k;
      base = substring 0 (stringLength name - stringLength end) name;
      real = replaceStrings ["m_"] ["s_"] (substring 0 2 base) + substring 2 (-1) base + tail;
    in
      if ending end name && among ["math"] ["${real}_template"] != null
      then [(toFile "${whole}.c" "#include <math-type-macros-${builtins.elemAt k 1}.h>\n#include <${real}_template.c>\n")]
      else [])
    kinds;
  in
    if fits == []
    then null
    else head fits;
  # what only passes a call on to the kernel is on a list, which ranks with the directory it is in
  lists = filter (d: has d "syscalls.list") sysdeps;
  listed = listToAttrs (map (d: {
      name = d;
      value = listToAttrs (concatMap (l: let
        w = match "([a-z][a-zA-Z0-9_]*)[ \t].*" l;
      in
        if w == null
        then []
        else [{name = head w; value = true;}]) (filter isString (split "\n" (readFile "${source}/${d}/syscalls.list"))));
    })
    lists);
  syscall = name: printed "${name}.S" (awk ./syscalls.awk ["-v" "want=${name}"] ++ map (d: "${source}/${d}/syscalls.list") lists);

  member = library: part: name: let
    module = modules.${called} or modules.other;
    called = {nonshared = "libc"; rtld-libc = "rtld";}.${library} or library;
    parts = [part "nss/nss_files" "resolv/nss_dns"];
    other = if substring 0 2 name == "m_" then ["s_${substring 2 (-1) name}"] else [];
    file =
      written.${name} or (first name (filter (x: x != null) [
        (if called == "rtld" then among sysdeps ["rtld-${name}"] else null)
        (first null (filter (x: x != null) (map (d:
          if listed ? ${d} && listed.${d} ? ${name} && !(elem name ["getdomain" "gethostname"])        # Linux has none for those two
          then syscall name
          else among [d] ([name] ++ other))
        sysdeps) ++ [null]))
        (among parts [name])
        (template name)
      ]));
    flags = (if library == "nonshared" then modules.nonshared else module) ++ flagsOf part name;
  in {
    inherit name part;
    s =
      if ending "\\.S" (kit.title file)
      then assembly gen called part (filter (f: f == "-DSHARED") flags) file
      else compile gen called part flags file;
  };
  members = library: concatLists (map (part: map (member library part) (words files.${library}.${part})) (attrNames files.${library}));
  objects = library: map (m: object m.name m.s) (members library);

  # ---- what is written before anything is compiled

  versions = want: printed "${want}.versions" (awk ./versions.awk ["-v" "want=${want}"] ++ [spoken]);
  spoken = kit.compile "Versions" (["-E" "-undef" "-I${early}"] ++ includes ++ system ++ ["-include" "${early}/config.h"]) (printed "Versions.h" (awk ./directives.awk []
    ++ filter pathExists (map (d: "${source}/${d}/Versions") (filter (d: !(elem d ["htl" "hurd" "mach"])) (attrNames (readDir source)) ++ sysdeps))));
  tunables = map (d: "${source}/${d}/dl-tunables.list") ["elf" "sysdeps/nptl" "sysdeps/x86_64/64" "sysdeps/x86"];
  libraries = ["rtld" "libc" "libm" "libresolv" "libpthread" "librt" "libdl" "libutil" "libanl"];
  early = tree "glibc-early" [
    (named "config.h" ./config.h)
    (text "libc-modules.h" (concatStringsSep "" (["#define MODULE_nonlib 1\n#define MODULE_extramodules 2\n#define MODULE_LIBS_BEGIN 3\n"]
      ++ builtins.genList (i: "#define MODULE_${builtins.elemAt libraries i} ${toString (i + 4)}\n") (builtins.length libraries))))
    (text "libc-abis.h" "enum { LIBC_ABI_DEFAULT, LIBC_ABI_UNIQUE, LIBC_ABI_IFUNC, LIBC_ABI_ABSOLUTE, LIBC_ABI_MAX };\n#define LIBC_ABIS_STRING \"libc ABIs: UNIQUE IFUNC ABSOLUTE\\n\"\n")
    (text "abi-tag.h" "")
    (text "gcc-macros.h" "")
    (text "runtime-linker.h" "#define RUNTIME_LINKER \"/usr/lib/ld-linux-x86-64.so.2\"\n")
    (text "trusted-dirs.h" "#define SYSTEM_DIRS \"/usr/lib/\"\n#define SYSTEM_DIRS_LEN 9\n#define SYSTEM_DIRS_MAX_LEN 9\n#define DL_DST_LIB \"lib\"\n")
    (text "gnu/lib-names.h" (concatStringsSep "" ["#ifndef __GNU_LIB_NAMES_H\n#define __GNU_LIB_NAMES_H 1\n#define LD_LINUX_X86_64_SO \"ld-linux-x86-64.so.2\"\n#define LD_SO LD_LINUX_X86_64_SO\n"
      (concatStringsSep "" (map (l: "#define ${head l}_SO \"${builtins.elemAt l 1}\"\n") [
        ["LIBANL" "libanl.so.1"] ["LIBC" "libc.so.6"] ["LIBDL" "libdl.so.2"] ["LIBGCC_S" "libgcc_s.so.1"] ["LIBM" "libm.so.6"] ["LIBNSS_COMPAT" "libnss_compat.so.2"] ["LIBNSS_DB" "libnss_db.so.2"]
        ["LIBNSS_DNS" "libnss_dns.so.2"] ["LIBNSS_FILES" "libnss_files.so.2"] ["LIBNSS_HESIOD" "libnss_hesiod.so.2"] ["LIBPTHREAD" "libpthread.so.0"] ["LIBRESOLV" "libresolv.so.2"] ["LIBRT" "librt.so.1"] ["LIBUTIL" "libutil.so.1"]
      ])) "#endif\n"]))
    (generated "dl-tunable-list.h" (awk ./tunables.awk [] ++ tunables))
  ];
  known = tree "glibc-known" [
    (named "." early)
    (named "first-versions.h" (versions "first"))
    (generated "abi-versions.h" (awk "${scripts}/abi-versions.awk" [] ++ [(versions "all")]))
  ];
  # how far into a structure something is, for what is written in assembly
  constant = names: map (name: named "${name}.h" (printed "${name}.h" (awk ./constants.awk [] ++ [
    (compile known "libc" "csu" ["-fPIC" "-DSHARED"]
      (printed "${name}.sym.c" (awk ./sym.awk [] ++ [(first "${name}.sym" (filter pathExists (map (d: "${source}/${d}/${name}.sym") (sysdeps ++ ["csu" "libio" "nptl"]))))])))
  ]))) (words names);
  gen = tree "glibc-gen" ([
      (named "." known)
      (generated "C-translit.h" (awk ./translit.awk [] ++ ["${source}/locale/C-translit.h.in"]))
      (generated "posix-conf-vars-def.h" (awk "${scripts}/gen-posix-conf-vars.awk" [] ++ ["${source}/posix/posix-conf-vars.list"]))
      (named "errlist-data-aux-shared.S" (compile known "libc" "stdio-common" modules.libc "${source}/stdio-common/errlist-data-gen.c"))
      (named "siglist-aux-shared.S" (compile known "libc" "stdio-common" modules.libc "${source}/stdio-common/siglist-gen.c"))
    ]
    ++ map (part: generated "plural-${part}.h" (awk ./plural.awk ["-v" "want=${part}"] ++ ["${source}/intl/plural.y"])) ["1" "2" "3"]
    ++ constant "tcb-offsets sem_t-align locale-defines jmp_buf-ssp ucontext_i cpu-features-offsets features-offsets tlsdesc libio-macros descr-const sigaltstack-offsets rtld-sizes link-defines rtld-offsets");
  written = {
    plural = "${./.}/plural.c";
    stub-syscalls = "${./.}/stub-syscalls.c";
  };

  # ---- what programs read

  stubs = "__compat_bdflush chflags fchflags gtty revoke setlogin sigreturn stty";
  headers = tree "glibc-headers" given;
  outer = tree "glibc-headers-but-scsi" (filter (h: match "scsi/.*" h.name == null) given);
  given = concatLists (attrValues (mapAttrs (part: names:
      map (n: named n (first n (filter pathExists (map (d: "${source}/${d}/${n}") (
          if part == "general"
          then sysdeps ++ ["."]
          else [part]
        ))))) (map (n: if ending "\\.def" n then n else "${n}.h") (words names))) files.headers))
    ++ [
      (named "gnu/lib-names.h" "${early}/gnu/lib-names.h")
      (text "gnu/stubs.h" (concatStringsSep "" (map (n: "#define __stub_${n}\n") (words stubs))))
      (generated "bits/syscall.h" (awk "${source}/sysdeps/unix/sysv/linux/gen-syscall-h.awk" [] ++ ["${source}/sysdeps/unix/sysv/linux/syscall-names.list"]))
    ];

  # ---- and the libraries

  link = name: args: run name kit.ld (["-shared" "-name" name] ++ args);
  note = object "abi-note" (compile gen "libc" "csu" ["-fPIE"] "${source}/csu/abi-note.c");
  loader = link "ld-linux-x86-64.so.2" (["-entry" "_start" "-map" (versions "ld")] ++ objects "rtld" ++ ["-if-needed"] ++ objects "rtld-libc" ++ builtins');
  libc = link "libc.so.6" (["-entry" "__libc_main" "-loader" "/usr/lib/ld-linux-x86-64.so.2" "-map" (versions "libc") note] ++ objects "libc" ++ [loader "-if-needed"] ++ builtins');
  small = library: name: link name (["-map" (versions library) note] ++ objects library ++ [libc loader "-if-needed"] ++ builtins');
in {
  # what goes into every program: where it starts, and what is too small to share
  nonshared = objects "nonshared";
  libc_nonshared = run "libc_nonshared.a" kit.ar (objects "nonshared");
  crt1 = object "crt1" (printed "crt1.s" (awk (toFile "join.awk" "{ print }\n") [] ++ [
    (assembly gen "libc" "csu" ["-DSHARED"] (among sysdeps ["start"]))
    (compile gen "libc" "csu" ["-fPIE"] "${source}/csu/abi-note.c")
    (compile gen "libc" "csu" ["-fPIE"] "${source}/csu/init.c")
  ]));
  crti = object "crti" (assembly gen "libc" "csu" [] (among sysdeps ["crti"]));
  crtn = object "crtn" (assembly gen "libc" "csu" [] (among sysdeps ["crtn"]));
  inherit source headers outer gen known early versions members objects loader libc;
  libm = small "libm" "libm.so.6";
  libresolv = small "libresolv" "libresolv.so.2";
  libpthread = small "libpthread" "libpthread.so.0";
  librt = small "librt" "librt.so.1";
  libdl = small "libdl" "libdl.so.2";
  libutil = small "libutil" "libutil.so.1";
  all = map (l: map (m: m.s) (members l)) (libraries ++ ["rtld-libc" "nonshared"]);
  libanl = small "libanl" "libanl.so.1";
}
