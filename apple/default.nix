# What it takes to build for the Mac, by the recipes in ../packages. Halfsong climbs from 245 bytes; here the ground is Apple's,
# as nobody else can make one: a kernel, a libSystem, and the compiler and headers that go with them. Those two are pinned.
# There is no room with a /usr of its own, as Apple seals the one there is. So each package is made for its own place in the
# store, and finds the others by theirs
{
  cpu, # of whom this is for. Only `tuned` packages ask
}: let
  inherit (builtins) attrNames concatStringsSep filter foldl' fromJSON genericClosure listToAttrs map readDir readFile;
  file = import ../packages/file.nix;

  # what is called the same is fetched for the Mac from pins.json, and everything else is what orion builds from
  read = f: fromJSON (readFile f);
  sources = foldl' (all: f: all // read (../packages/sources + "/${f}")) {} (attrNames (readDir ../packages/sources)) // read ../pins.json;

  # nothing but what is sealed, and a line of shell
  plain = name: environment: script:
    derivation ({
        inherit name;
        system = "aarch64-darwin";
        builder = "/bin/bash";
        args = ["-euc" script];
        PATH = "/usr/bin:/bin:/usr/sbin:/sbin";
        LC_ALL = "C";
      }
      // environment);
  # a file, which may speak of what is built
  written = name: content: plain name {inherit content; passAsFile = ["content"];} "cp $contentPath $out";

  # ---- the ground

  clt = plain "clt-${sources.clt.version}" {} ''
    cd $TMPDIR
    for p in ${file sources.clt.url sources.clt.hash} ${file sources.clt-sdk.url sources.clt-sdk.hash}; do
      pkgutil --expand-full $p x; ditto x/Payload/Library/Developer/CommandLineTools $out; rm -rf x
    done
    cd $out; ln -sfn MacOSX${sources.clt-sdk.version}.sdk SDKs/MacOSX.sdk
  '';
  sdk = "${clt}/SDKs/MacOSX.sdk";
  # Apple has these libraries, but tells nobody in the way that is asked
  known = plain "known" {} ''
    mkdir -p $out/lib/pkgconfig; cd $out/lib/pkgconfig; h=${sdk}/usr/include
    say() { printf 'Name: %s\nDescription: of macOS\nVersion: %s\nLibs: %s\nCflags: %s\n' "$1" "$2" "$3" "''${4-}" >$1.pc; }
    word() { sed -n "s/^# *define *$2 *\"*\([0-9.]*\).*/\1/p" $h/$1 | head -n 1; }
    say zlib "$(word zlib.h ZLIB_VERSION)" -lz
    say bzip2 1.0.8 -lbz2
    say expat "$(word expat.h XML_MAJOR_VERSION).$(word expat.h XML_MINOR_VERSION).$(word expat.h XML_MICRO_VERSION)" -lexpat
    say libffi 3.4 -lffi "-I$h/ffi"
    say libxml-2.0 "$(word libxml2/libxml/xmlversion.h LIBXML_DOTTED_VERSION)" -lxml2 "-I$h/libxml2"
    for n in ncurses ncursesw tinfo; do say $n "$(word curses.h NCURSES_VERSION)" -lncurses; done
    say libedit 3.1 -ledit
  '';

  # what is in the ground already, or is only for Linux. Who uses it gets nothing
  given = listToAttrs (map (name: {inherit name; value = {given = true;};}) [
    "bash" "bind" "bzip2" "expat" "findutils" "file" "flex" "gperf" "libclang" "libffi" "libxml2" "ncurses" "pam" "perl" "readline" "unzip" "which" "xxd"
    "acl" "attr" "glibc-extra" "libatomic" "libcap" "libdrm" "libseccomp" "libva" "libxcrypt" "pcsclite" "sandbox-shell" "systemd" "util-linux" "wayland-protocols"
  ]);
  real = filter (p: !(p ? given));
  # packages, and all that they use
  whole = list:
    map (p: p.package) (genericClosure {
      startSet = map (p: {key = p.drvPath; package = p;}) (real list);
      operator = p: map (u: {key = u.drvPath; package = u;}) (real (p.package.uses or []));
    });

  kit = {inherit written;};
  vendored = import ../packages/cargo.nix {inherit kit file;};
  package = import ./package.nix {inherit cpu clt sdk known plain whole vendored;};
  world = first: let
    base = builtins.attrValues first;
    different = import ./different.nix (name: import ../packages/pin.nix sources.${name}) self;
    self = import ../packages/recipes.nix {
      inherit file vendored sources;
      takes = false;
      inherit (given) libclang;
      llvm-tools = null;
      compilers = [];
      package = said: package ({inherit base;} // said // (different.${said.name} or (_: {})) said);
      shipped = name: parts:
        plain name {} (concatStringsSep "\n" (map (p: let
          at = builtins.elemAt (builtins.match "([^=]*)=(.*)" p);
        in "mkdir -p $out/${at 0}; /bin/cp -cR ${at 1}/. $out/${at 0}; chmod -R u+w $out/${at 0}")
        parts))
        // {uses = [];};
      more = args: self: given // import ./recipes.nix (args // {inherit plain;}) self // first;
    };
  in
    self;
  # build scripts are written for the commands of GNU, and the first of those are made with what there is
  packages = world {inherit (world {}) coreutils sed grep gawk tar patch;};
in {
  inherit packages sources plain written whole clt sdk;
}
