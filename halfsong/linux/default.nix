# The kernel's headers, for programs
{kit}: let
  inherit (kit) printed named text tree awk;
  inherit (builtins) attrNames concatMap filter listToAttrs map match readDir;

  source = fetchTarball {
    url = "https://github.com/gregkh/linux/archive/refs/tags/v7.4.tar.gz";
    sha256 = "sha256-rtoKXWwzS0pGB7WWTVugHdR+Jg78olI8S15EK4oiJdA=";
  };
  # every header under a directory, by its name from there
  headers = dir: below: let
    here = readDir "${dir}/${below}";
  in
    concatMap (n: let
      name = "${below}${n}";
    in
      if here.${n} == "directory"
      then headers dir "${name}/"
      else if match ".*\\.h" n != null
      then [name]
      else []) (attrNames here);
  from = dir: map (h: named h (printed (baseNameOf h) [awk "-f" ./headers.awk "${dir}/${h}"])) (headers dir "");
  ours = "${source}/arch/x86/include/uapi";
  general = "${source}/include/uapi";
  has = listToAttrs (map (h: {name = h; value = true;}) (headers ours ""));
in {
  inherit source;
  headers = tree "linux-headers" (from general ++ from ours
    # what this machine has nothing of its own to say about
    ++ map (h: text "asm/${h}" "#include <asm-generic/${h}>\n") (filter (h: match "Kbuild|errno-base.h|hugetlb_encode.h|int-ll?64.h|.*-common.h|signal-defs.h" h == null && !(has ? "asm/${h}")) (attrNames (readDir "${general}/asm-generic")))
    ++ [
      (named "asm/unistd_64.h" (printed "unistd_64.h" [awk "-f" ./numbers.awk "${source}/arch/x86/entry/syscalls/syscall_64.tbl"]))
      (text "linux/version.h" ''
        #define LINUX_VERSION_CODE ((7 << 16) + (4 << 8))
        #define KERNEL_VERSION(a,b,c) (((a) << 16) + ((b) << 8) + ((c) > 255 ? 255 : (c)))
        #define LINUX_VERSION_MAJOR 7
        #define LINUX_VERSION_PATCHLEVEL 4
        #define LINUX_VERSION_SUBLEVEL 0
      '')
    ]);
}
