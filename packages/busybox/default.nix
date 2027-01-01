# busybox: a shell and the everyday commands, for the build scripts of others; or some of them
{
  kit,
  room, # name: command: runs it where /usr has a compiler
  source,
}: let
  inherit (kit) awk generated left named out printed step text tree;
  inherit (builtins) attrNames concatLists concatMap concatStringsSep filter isString match readDir split toFile;
  words = s: filter (w: isString w && w != "") (split "[ \n]+" s);
  applets = words ''
    ash sh [ [[ test awk basename bunzip2 bzip2 cat chmod chown chgrp cksum clear cmp comm cp cut date dd diff dirname dos2unix du echo ed egrep env
    expand expr false fgrep find fold fsync getopt grep groups gunzip gzip head hexdump hostname id install kill less ln logname ls md5sum mkdir
    mkfifo mknod mktemp more mv nice nl nohup nproc od paste patch pgrep pkill printenv printf ps pwd readlink realpath renice rev rm rmdir sed seq setsid
    sha1sum sha256sum sha512sum shuf sleep sort split stat strings stty sum sync tac tail tar tee time timeout touch tr true truncate tsort tty uname
    unexpand uniq unix2dos unlink unlzma unxz unzip usleep uudecode uuencode vi wc wget which whoami xargs xxd xzcat yes zcat'';
  choices = {
    SH_IS_ASH = "y";
    SH_IS_HUSH = "n";
    SHELL_ASH = "y";
    BASH_IS_NONE = "y";
    ASH_BASH_COMPAT = "y";
    FEATURE_COMPRESS_USAGE = "n";
    SHOW_USAGE = "n";
    PREFER_APPLETS = "n";
    FEATURE_SYSLOG = "y";
    SELINUX = "n";
    PAM = "n";
    FEATURE_WGET_HTTPS = "n";
    FEATURE_WGET_OPENSSL = "n";
    BUSYBOX_EXEC_PATH = "\"/usr/bin/busybox\"";
  };
  # everything in it that says something about how it is built
  dirs = d: let
    here = readDir "${source}/${d}";
  in
    [d] ++ concatMap (n: if here.${n} == "directory" then dirs "${d}/${n}" else []) (attrNames here);
  files = concatMap (d: map (n: "${source}/${d}/${n}") (filter (n: match ".*\\.c|Config\\.src|Kbuild\\.src" n != null) (attrNames (readDir "${source}/${d}"))))
    (concatMap dirs ["archival" "console-tools" "coreutils" "debianutils" "e2fsprogs" "editors" "findutils" "init" "klibc-utils" "libbb" "libpwdgrp" "loginutils" "mailutils" "miscutils" "modutils" "networking" "printutils" "procps" "runit" "selinux" "shell" "sysklogd" "util-linux"]);
  told = want: [awk "-v" "want=${want}" "-v" "root=${source}" "-v" "applets=${concatStringsSep " " applets}" "-v" "choices=${concatStringsSep " " (map (c: "${c}=${choices.${c}}") (attrNames choices))}" "-f" ./config.awk "${source}/Config.in"] ++ files;
  insert = what: [awk "-v" "what=${what}" "-f" ./insert.awk "${source}/include/${what}${if what == "applet" then "s" else ""}.src.h"] ++ files;

  configured = tree "busybox-source" [
    (named "applets/." "${source}/applets")
    (named "include/." "${source}/include")
    (generated "include/autoconf.h" (told "autoconf"))
    (generated "include/applets.h" (insert "applet"))
    (generated "include/usage.h" (insert "usage"))
    (text "include/bbconfigopts.h" "")
    (text "include/usage_compressed.h" "")
    (text "include/embedded_scripts.h" "#define NUM_SCRIPTS 0\n")
    (text "include/common_bufsiz.h" "enum { COMMON_BUFSIZE = 1024 };\nextern char bb_common_bufsiz1[];\n#define setup_common_bufsiz() ((void)0)\n")
  ];
  tables = room "busybox-tables" [kit.runner "-in" out (room "applet_tables" ["/usr/bin/clang" "-w" "-o" out "${configured}/applets/applet_tables.c"]) "applet_tables.h" "NUM_APPLETS.h"];
  busybox = room "busybox" (["/usr/bin/clang" "-O2" "-w" "-std=gnu99" "-funsigned-char" "-fno-strict-aliasing" "-o" out "-I${tables}" "-I${configured}/include" "-I${source}/libbb"]
    ++ ["-include" "${configured}/include/autoconf.h" "-D_GNU_SOURCE" "-D_FILE_OFFSET_BITS=64" "-DBB_VER=\"1.37.0\"" "-DAUTOCONF_TIMESTAMP=\"chain\"" "-DKBUILD_BASENAME=\"busybox\""]
    ++ ["${configured}/applets/applets.c" "@${printed "busybox-files" (told "files")}" "-lm"]);
in
  chosen: tree "busybox-1.37.0" ([(named "bin/busybox" busybox)] ++ map (a: named "bin/${a}" busybox) (if chosen == null then applets else chosen))
