# A package, of what ../packages/package.nix is told: the same words, for a place that is not /usr. See build.sh
{
  clt, # Apple's compiler, and sdk its headers
  sdk,
  known,
  plain,
  whole, # a package, and all that it uses
  vendored,
  cpu,
}: {
  name,
  version,
  source ? null,
  uses ? [],
  tools ? [],
  how ? "configure",
  flags ? [],
  build ? null,
  before ? "",
  after ? "",
  environment ? {},
  c ? "",
  tuned ? false,
  crate ? ".",
  lock ? "${source}/Cargo.lock",
  git ? {},
  base, # the commands of GNU
}: let
  inherit (builtins) attrNames concatStringsSep isString map replaceStrings toString;
  quote = s: "'${replaceStrings ["'"] ["'\\''"] (toString s)}'";
  given = concatStringsSep " " (map quote flags);
  compiled = "-O2 -fstack-protector-strong${if tuned then " -mcpu=${cpu}" else ""}";
  variables = {CFLAGS = "${compiled} ${c}"; CXXFLAGS = compiled;} // environment;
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
      cmake -G Ninja -S . -B /build/made -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_LIBEXECDIR=lib -DCMAKE_INSTALL_SYSCONFDIR=/etc -DCMAKE_INSTALL_NAME_DIR=/usr/lib -DCMAKE_BUILD_TYPE=Release ${given}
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
  runs = whole uses;
  near = whole (uses ++ tools ++ base) ++ [known];
in
  plain "${name}-${version}" {
    recipe = concatStringsSep "\n" (
      map (key: "export ${key}=${quote variables.${key}}") (attrNames variables)
      ++ [
        before
        (
          if how == "cargo"
          then vendored {inherit lock git;}
          else ""
        )
        (
          if isString build
          then build
          else ways.${how}
        )
        after
      ]
    );
    passAsFile = ["recipe"];
    inherit near runs known;
    source =
      if source == null
      then ""
      else source;
    PATH = concatStringsSep ":" (map (p: "${p}/bin") near ++ ["${clt}/usr/bin" "/usr/bin" "/bin" "/usr/sbin" "/sbin"]);
    DEVELOPER_DIR = clt;
    SDKROOT = sdk;
    LIBCLANG_PATH = "${clt}/usr/lib";
    SHELL = "/bin/sh";
    SOURCE_DATE_EPOCH = "315532800";
    ZERO_AR_DATE = "1";
    MACOSX_DEPLOYMENT_TARGET = "27.0";
    LDFLAGS = "-Wl,-headerpad_max_install_names"; # room for the place where a library is
    CC = "clang";
    CXX = "clang++";
  }
  ". ${./build.sh} ${./here.pl}"
  // {inherit uses version;}
