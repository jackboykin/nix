# zlib, as it comes with GCC, for others to use
{
  kit,
  source,
  headers,
  libraries,
}: let
  flags = ["-O2" "-fPIC" "-fno-omit-frame-pointer" "-mno-omit-leaf-frame-pointer" "-DHAVE_HIDDEN" "-DHAVE_UNISTD_H" "-DHAVE_STDARG_H" "-D_LARGEFILE64_SOURCE=1" "-nostdinc"] ++ builtins.concatMap (d: ["-isystem" d]) headers;
  objects = map (n: kit.run "${n}.o" kit.as [(kit.compile "${n}.s" flags "${source}/${n}.c")]) ["adler32" "compress" "crc32" "deflate" "gzclose" "gzlib" "gzread" "gzwrite" "infback" "inffast" "inflate" "inftrees" "trees" "uncompr" "zutil"];
in {
  headers = kit.tree "zlib-headers" [(kit.named "zlib.h" "${source}/zlib.h") (kit.named "zconf.h" "${source}/zconf.h")];
  libz = kit.run "libz.so.1" kit.ld (["-shared" "-name" "libz.so.1" "-map" "${source}/zlib.map"] ++ objects ++ libraries);
}
