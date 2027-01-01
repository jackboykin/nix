# A package: built by its own build scripts, in a room where /usr is what it needs, what
# those need in turn to run, and the everyday things
{
  kit,
  cpu,
  base, # what every room has
  whole, # a package, and all that it uses
  vendored, # those a lock file of cargo names, where cargo looks
}: {
  name,
  version,
  source ? null, # where it comes from, if it reads anything
  uses ? [], # it needs these to run, and so does whoever uses it
  tools ? [], # and these only to be built
  how ? "configure",
  flags ? [],
  build ? null, # a script, when it is not done in one of the usual ways
  before ? "",
  after ? "",
  environment ? {},
  c ? "", # what else its C is compiled with
  tuned ? false, # for this CPU and no older one. What counts looks for itself at what there is, in most
  crate ? ".", # which of a Rust project
  lock ? "${source}/Cargo.lock", # if it has none
  git ? {}, # of its crates
}: let
  inherit (builtins) concatMap concatStringsSep map toString;
  read =
    if source == null
    then builtins.path {name = "nothing"; path = ./.; filter = _: _: false;}
    else source;
  quoted = map (f: "'${builtins.replaceStrings ["'"] ["'\\''"] (toString f)}'") flags;
  given = concatStringsSep " " quoted;
  # and the C library looks where it can whether what is written fits
  compiled = "-O2 -D_FORTIFY_SOURCE=3${if tuned then " -march=${cpu}" else ""}";
  ways = {
    configure = ''
      ./configure --prefix=/usr --libdir=/usr/lib --bindir=/usr/bin --sbindir=/usr/bin --libexecdir=/usr/lib --sysconfdir=/etc --localstatedir=/var --disable-static ${given}
      make -j$NIX_BUILD_CORES
      make install DESTDIR=/build/out
    '';
    meson = ''
      meson setup /build/made --prefix=/usr --libdir=lib --bindir=bin --sbindir=bin --libexecdir=lib --sysconfdir=/etc --localstatedir=/var --buildtype=release --wrap-mode=nodownload ${given}
      ninja -C /build/made -j$NIX_BUILD_CORES
      DESTDIR=/build/out meson install -C /build/made --no-rebuild
    '';
    cmake = ''
      cmake -G Ninja -S . -B /build/made -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_LIBEXECDIR=lib -DCMAKE_INSTALL_SYSCONFDIR=/etc -DCMAKE_BUILD_TYPE=Release ${given}
      # a file of QML is compiled by what others say their types are, as far as they have said it by then: so all of them first
      ninja -C /build/made -t targets all | sed -n 's/^\(all_qmltyperegistrations\|[^/]*_copy_\(qml\|res\)\): .*/\1/p' | xargs -r ninja -C /build/made -j$NIX_BUILD_CORES
      # and what was compiled on the way there, before all was said, once more
      find /build/made -path '*/.rcc/qmlcache/*.cpp' -delete
      ninja -C /build/made -j$NIX_BUILD_CORES
      DESTDIR=/build/out ninja -C /build/made install
    '';
    cargo = ''
      cargo install --frozen --no-track -j$NIX_BUILD_CORES --path ${crate} --root /build/out/usr ${given}
    '';
    make = ''
      make -j$NIX_BUILD_CORES ${given}
      make install DESTDIR=/build/out ${given}
    '';
  };
  package =
    derivation ({
        name = "${name}-${version}";
        system = "x86_64-linux";
        builder = kit.room;
        args =
          concatMap (p: ["-usr" p]) (whole (tools ++ uses ++ base))
          ++ [
            "/usr/bin/sh"
            "-euc"
            ''
              # a build that may not use the whole machine is in no hurry: others go first, and it starts a file only while
              # there is room. make asks the kernel how many run, and so does our ninja
              [ $NIX_BUILD_CORES -ge $(nproc) ] || { renice -n 19 $$; export MAKEFLAGS=-l$(nproc); }
              mkdir -p out/usr
              cp -rp ${read} work
              chmod -R u+w work
              cd work
              ${before}
              ${
                (
                  if how == "cargo"
                  then vendored {inherit lock git;}
                  else ""
                )
                + (
                  if build == null
                  then ways.${how}
                  else build
                )
              }
              ${after}
              . ${./finish.sh}
            ''
          ];
        PATH = "/usr/bin";
        HOME = "/build";
        SHELL = "/usr/bin/sh";
        LC_ALL = "C";
        SOURCE_DATE_EPOCH = "315532800";
        CC = "clang";
        CXX = "clang++";
        AR = "llvm-ar";
        NM = "llvm-nm";
        RANLIB = "llvm-ranlib";
        STRIP = "llvm-strip";
        OBJCOPY = "llvm-objcopy";
        CFLAGS = "${compiled} ${c}";
        CXXFLAGS = compiled;
      }
      // environment)
    // {inherit uses version;};
in
  package
