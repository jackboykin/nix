# All of it as an ordinary /usr, where compilers and programs look by themselves
{
  kit,
  glibc,
  libgcc,
  cplusplus,
  zlib,
  linux,
  include,
}: let
  inherit (kit) named text tree;
  at = dir: map (p: named "${dir}/${kit.title p}" p);
  gcc = "lib/gcc/x86_64-pc-linux-gnu/16";
  script = name: content: text "lib/${name}" "OUTPUT_FORMAT(elf64-x86-64)\n${content}\n";
in
  tree "usr" (
    at "lib" (with glibc; [loader libc libm libresolv libpthread librt libdl libutil libanl crt1 crti crtn libc_nonshared])
    ++ at "lib" [libgcc.libgcc_s cplusplus.libstdcxx zlib.libz]
    ++ [
      (named "lib/Scrt1.o" glibc.crt1)
      (script "libc.so" "GROUP ( /usr/lib/libc.so.6 /usr/lib/libc_nonshared.a AS_NEEDED ( /usr/lib/ld-linux-x86-64.so.2 ) )")
      (script "libgcc_s.so" "GROUP ( /usr/lib/libgcc_s.so.1 -lgcc )")
      (named "lib/libm.so" glibc.libm)
      (named "lib/libresolv.so" glibc.libresolv)
      (named "lib/libstdc++.so" cplusplus.libstdcxx)
      (named "lib/libz.so" zlib.libz)
      (text "lib/pkgconfig/zlib.pc" "Name: zlib\nDescription: compression\nVersion: 1.3.1\nLibs: -lz\nCflags:\n")
    ]
    # all in libc by now, but still asked for by name
    ++ map (n: script "lib${n}.a" "GROUP ( )") ["pthread" "rt" "dl" "util"]
    ++ at gcc [libgcc.libgcc libgcc.libgcc_eh]
    ++ map (n: named "${gcc}/${n}.o" libgcc.crtbegin) ["crtbegin" "crtbeginS"]
    ++ map (n: named "${gcc}/${n}.o" libgcc.crtend) ["crtend" "crtendS"]
    ++ [
      (named "${gcc}/include" include)
      (named "include/c++/16" cplusplus.headers)
      (named "include/." zlib.headers)
      (named "include/." glibc.outer)
      # glibc and the kernel both have one of these
      (named "include/scsi/." "${glibc.headers}/scsi")
      (named "include/scsi/." "${linux.headers}/scsi")
    ]
    ++ map (d: named "include/${d}" "${linux.headers}/${d}") ["asm" "asm-generic" "cxl" "drm" "fwctl" "linux" "misc" "mtd" "rdma" "regulator" "sound" "video" "xen"]
  )
