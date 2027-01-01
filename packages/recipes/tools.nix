# What one types, and is built here: a shell, an editor, Nix, and the commands
{
  p, # NAME, and what is special about it: a package
  lean,
  shared,
  cargo,
  auto,
  source,
  sources,
  libclang,
  ...
}: self:
with self; let
  inherit (builtins) attrValues concatStringsSep mapAttrs;
  # a program in Go, and the modules it takes in, each where its name says. That is how Go did it before modules, and all it needs
  go-program = name: modules: more:
    p name (more
      // {
        tools = [go];
        build = ''
          export GO111MODULE=off GOPATH=/build/go CGO_ENABLED=0
          ${concatStringsSep "\n" (attrValues (mapAttrs (to: from: "mkdir -p /build/go/src/${to}; cp -r ${from}/. /build/go/src/${to}") modules))}
          mkdir -p /build/go/src/it; cp -r . /build/go/src/it/${name}; cd /build/go/src/it/${name}
          go build -trimpath -ldflags '-s -w' -o /build/out/usr/bin/${name} .
        '';
      });
  # a program in Python, with all it needs beside it. Its makers ship these ready to run
  python-program = name: command: module: main: needs: more:
    p name {
      inherit (sources."py-${name}") version;
      source = source "py-${name}";
      uses = [python-release] ++ more.uses or [];
      tools = more.tools or [];
      build = ''
        to=/build/out/usr/lib/${name}
        mkdir -p $to /build/out/usr/bin
        for d in ${concatStringsSep " " (map (n: source "py-${n}") ([name] ++ needs))}; do cp -r $d/. $to/; chmod -R u+w $to; done
        printf '%s\n' '#!/usr/bin/python3.15' 'import sys' 'sys.path.insert(0, "/usr/lib/${name}")' 'from ${module} import ${main}' 'sys.exit(${main}())' >/build/out/usr/bin/${command}
        chmod 755 /build/out/usr/bin/${command}
        ${more.also or ""}
        python3.15 -m compileall -q --invalidation-mode unchecked-hash -s /build/out $to || true
      '';
    };
in {
  # ---- libraries

  bzip2 = p "bzip2" {
    build = ''
      make -f Makefile-libbz2_so CC=clang CFLAGS='-O2 -fPIC -D_FILE_OFFSET_BITS=64'
      make bzip2 bzip2recover CC=clang
      cd /build/out; mkdir -p usr/bin usr/lib usr/include; cp /build/work/bzip2 /build/work/bzip2recover usr/bin; cp /build/work/bzlib.h usr/include
      cp -P /build/work/libbz2.so.1.0* usr/lib; ln -s libbz2.so.1.0 usr/lib/libbz2.so.1; ln -s libbz2.so.1.0 usr/lib/libbz2.so; ln -s bzip2 usr/bin/bunzip2; ln -s bzip2 usr/bin/bzcat
    '';
  };
  libarchive = p "libarchive" {how = "cmake"; uses = [acl attr bzip2 xz zstd openssl libxml2]; flags = ["-DENABLE_TEST=OFF" "-DENABLE_WERROR=OFF"];};
  libnl = p "libnl" {tools = [flex bison pkgconf autoconf automake libtool perl]; before = "[ -e configure ] || autoreconf -fi"; flags = ["--disable-cli"]; after = "rm -rf /build/out/etc";};
  libpcap = p "libpcap" {uses = [libnl]; tools = [flex bison pkgconf autoconf]; before = "[ -e configure ] || autoreconf -fi"; flags = ["--with-libnl" "--disable-dbus" "--disable-rdma"]; after = "rm -f /build/out/usr/lib/*.a";};
  libsodium = p "libsodium" {};
  libblake3 = shared "libblake3" {before = "cd c";};
  nlohmann_json = p "nlohmann_json" {how = "cmake"; flags = ["-DJSON_BuildTests=OFF"];};
  toml11 = p "toml11" {how = "cmake";};
  editline = p "editline" {uses = [ncurses]; tools = auto; before = "sh autogen.sh"; after = "rm -rf /build/out/usr/share/man/man3";};
  boehmgc = shared "boehmgc" {flags = ["-Denable_cplusplus=ON" "-Denable_large_config=ON" "-Denable_docs=OFF" "-DCMAKE_C_FLAGS=-DINITIAL_MARK_STACK_SIZE=1048576"];};
  lowdown = p "lowdown" {
    tools = [which];
    build = ''
      # written for the make of BSD
      sed -i 's/^\.\(ifdef\|else\|endif\)/\1/; s/^\.if \(.*\) == "\(.*\)"/ifeq (\1,\2)/' Makefile
      ./configure PREFIX=/usr MANDIR=/usr/share/man SBINDIR=/usr/bin
      make -j$NIX_BUILD_CORES
      make install install_shared DESTDIR=/build/out
      rm -f /build/out/usr/lib/*.a
    '';
  };
  boost = p "boost" {
    uses = [bzip2 icu xz zstd];
    tools = [python bash];
    build = ''
      bash bootstrap.sh --with-toolset=clang --prefix=/usr
      ./b2 install -j$NIX_BUILD_CORES --prefix=/build/out/usr toolset=clang variant=release link=shared runtime-link=shared threading=multi --layout=system --without-python --without-graph_parallel --without-mpi || true
      [ -e /build/out/usr/lib/libboost_url.so ]
    '';
  };
  libgit2 = shared "libgit2" {uses = [libssh2 openssl pcre2]; tools = [python]; flags = ["-DUSE_SSH=ON" "-DUSE_HTTPS=OpenSSL" "-DREGEX_BACKEND=pcre2" "-DBUILD_TESTS=OFF" "-DBUILD_CLI=OFF"];};
  libssh2 = p "libssh2" {uses = [openssl]; flags = ["--disable-examples-build" "--disable-tests"];};
  nghttp2 = p "nghttp2" {tools = [pkgconf]; flags = ["--enable-lib-only"];};
  libunistring = p "libunistring" {};
  libidn2 = p "libidn2" {uses = [libunistring]; flags = ["--disable-nls" "--disable-doc"];};
  libpsl = lean "libpsl" {source = source "libpsl-release"; uses = [libidn2 libunistring]; tools = [python]; flags = ["-Druntime=libidn2" "-Dbuiltin=true" "-Dtests=false" "-Ddocs=false"];};
  libcbor = shared "libcbor" {};
  libfido2 = p "libfido2" {how = "cmake"; uses = [libcbor openssl systemd]; flags = ["-DBUILD_EXAMPLES=OFF" "-DBUILD_STATIC_LIBS=OFF" "-DBUILD_MANPAGES=OFF" "-DUSE_PCSC=OFF" "-DUDEV_RULES_DIR=/usr/lib/udev/rules.d"];};
  libmnl = p "libmnl" {};
  libnftnl = p "libnftnl" {uses = [libmnl]; tools = [pkgconf];};
  libuv = shared "libuv" {flags = ["-DLIBUV_BUILD_TESTS=OFF"];};
  libgpg-error = p "libgpg-error" {flags = ["--disable-nls" "--disable-doc" "--disable-tests" "--enable-install-gpg-error-config"];};
  libgcrypt = p "libgcrypt" {uses = [libgpg-error]; flags = ["--disable-doc"];};
  c-ares = p "c-ares" {how = "cmake"; flags = ["-DCARES_BUILD_TOOLS=OFF" "-DCARES_BUILD_TESTS=OFF"];};
  speexdsp = p "speexdsp" {flags = ["--disable-examples"];};
  oniguruma = p "oniguruma" {};
  libpipeline = p "libpipeline" {};
  gdbm = p "gdbm" {uses = [readline]; flags = ["--disable-nls" "--enable-libgdbm-compat"];};
  nspr = p "nspr" {
    build = ''
      cd nspr 2>/dev/null || true
      ./configure --prefix=/usr --enable-64bit --enable-optimize --disable-debug
      make -j$NIX_BUILD_CORES
      make install DESTDIR=/build/out
      rm -rf /build/out/usr/lib/*.a /build/out/usr/bin /build/out/usr/share
    '';
  };

  nss = p "nss" {
    uses = [nspr sqlite];
    tools = [perl coreutils which];
    build = ''
      make -j$NIX_BUILD_CORES BUILD_OPT=1 USE_64=1 CC=clang CCC=clang++ NSPR_INCLUDE_DIR=/usr/include/nspr NSPR_LIB_DIR=/usr/lib USE_SYSTEM_ZLIB=1 ZLIB_LIBS=-lz NSS_USE_SYSTEM_SQLITE=1 NSS_ENABLE_WERROR=0 NSS_DISABLE_GTESTS=1 NSDISTMODE=copy
      cd /build/out/usr; mkdir -p lib/pkgconfig include
      cp -L /build/dist/Linux*/lib/*.so lib/
      cp -rL /build/dist/public/nss include/
      printf '%s\n' 'Name: NSS' 'Description: Network Security Services' 'Version: ${sources.nss.version}' 'Requires: nspr' 'Libs: -lssl3 -lsmime3 -lnss3 -lnssutil3' 'Cflags: -I/usr/include/nss' >lib/pkgconfig/nss.pc
    '';
  };

  nettle = p "nettle" {uses = [gmp]; tools = [m4]; flags = ["--disable-documentation"];};
  libtasn1 = p "libtasn1" {flags = ["--disable-doc"];};
  gnutls = p "gnutls" {uses = [gmp libidn2 libtasn1 libunistring nettle zstd]; tools = [pkgconf]; flags = ["--without-p11-kit" "--with-default-trust-store-file=/etc/ssl/certs/ca-certificates.crt" "--disable-doc" "--disable-tests" "--disable-tools" "--disable-nls" "--disable-cxx" "--without-tpm" "--without-tpm2"];};
  cups = p "cups" {uses = [openssl]; tools = [pkgconf]; flags = ["--with-components=libcups" "--with-tls=openssl" "--disable-dbus" "--disable-gssapi" "--with-dnssd=no"]; after = "rm -rf /build/out/etc /build/out/var /build/out/run /build/out/usr/share";};
  icoutils = p "icoutils" {uses = [libpng]; tools = [perl]; flags = ["--disable-nls"]; environment.CFLAGS = "-O2 -std=gnu17";};

  # ---- what a login needs

  nushell = cargo "nushell" {tools = [cmake perl python];};
  helix = cargo "helix" {
    tools = [git];
    crate = "helix-term";
    environment = {HELIX_DISABLE_AUTO_GRAMMAR_BUILD = "1"; HELIX_DEFAULT_RUNTIME = "/usr/lib/helix/runtime";};
    after = ''
      tar xJf ${source "helix-grammars"} runtime/grammars/sources 2>/dev/null || tar xJf ${source "helix-grammars"}
      mkdir -p /build/.config/helix; ln -s $PWD/runtime /build/.config/helix/ # where it looks first
      /build/out/usr/bin/hx --grammar build
      rm -rf runtime/grammars/sources
      cd /build/out/usr; mkdir -p lib/helix share/applications share/icons/hicolor/256x256/apps
      cp -r /build/work/runtime lib/helix/
      cp /build/work/contrib/Helix.desktop share/applications/; cp /build/work/contrib/helix.png share/icons/hicolor/256x256/apps/
    '';
  };
  curl = p "curl" {
    uses = [brotli libidn2 libpsl nghttp2 openssl zstd];
    tools = [pkgconf perl];
    flags = ["--with-openssl" "--with-ca-bundle=/etc/ssl/certs/ca-certificates.crt" "--enable-versioned-symbols" "--disable-docs" "--disable-ldap"];
  };
  git = p "git" {
    uses = [curl expat openssl pcre2 perl];
    how = "make";
    flags = ["prefix=/usr" "gitexecdir=/usr/lib/git-core" "sysconfdir=/etc" "CC=clang" "PERL_PATH=/usr/bin/perl" "SHELL_PATH=/usr/bin/sh" "USE_LIBPCRE2=1" "NO_GETTEXT=1" "NO_TCLTK=1" "NO_PYTHON=1" "INSTALL_SYMLINKS=1" "NO_RUST=1"];
    after = ''
      cd /build/out/usr; mkdir -p share/man
      cp /build/work/contrib/git-jump/git-jump /build/work/contrib/credential/netrc/git-credential-netrc bin/ 2>/dev/null || cp /build/work/contrib/git-jump/git-jump bin/
      rm -r share/git-core/templates/*/ # samples, and others than git copy them so that they cannot write there
      cp -r ${source "git-manpages"}/man[157] share/man/
    '';
  };
  openssh = p "openssh" {
    uses = [libfido2 libxcrypt openssl pam];
    tools = [pkgconf];
    flags = ["--sysconfdir=/etc/ssh" "--libexecdir=/usr/lib/ssh" "--with-pam" "--with-security-key-builtin=yes" "--with-privsep-path=/var/empty" "--with-pid-dir=/run" "--with-default-path=/usr/bin" "--with-mantype=doc" "--disable-strip"];
    before = "sed -i 's/-m 4711/-m 711/' Makefile.in"; # who may do what is not for a package to say
    after = "rm -rf /build/out/etc /build/out/var; install -m 755 contrib/ssh-copy-id /build/out/usr/bin/";
  };
  nftables = p "nftables" {uses = [libmnl libnftnl gmp readline]; tools = [pkgconf flex bison]; flags = ["--with-cli=readline" "--without-json" "--disable-man-doc"]; after = "rm -rf /build/out/etc";};
  iproute2 = p "iproute2" {
    uses = [elfutils libcap libmnl];
    tools = [pkgconf flex bison bash];
    build = ''
      ./configure --prefix /usr --libdir /usr/lib
      make -j$NIX_BUILD_CORES CC=clang HOSTCC=clang SBINDIR=/usr/bin CONFDIR=/usr/share/iproute2 CONF_USR_DIR=/usr/share/iproute2
      make install DESTDIR=/build/out SBINDIR=/usr/bin CONF_USR_DIR=/usr/share/iproute2 ARPDDIR=/var/lib/arpd
      rm -rf /build/out/var /build/out/usr/share/bash-completion
    '';
  };
  iputils = p "iputils" {how = "meson"; uses = [libcap]; flags = ["-DBUILD_MANS=false" "-DUSE_IDN=false" "-DUSE_GETTEXT=false" "-DNO_SETCAP_OR_SUID=true" "-DSKIP_TESTS=true"];};
  # the /bin/sh that Nix gives to builds has to stand alone, and Zig has the C library for that
  sandbox-shell = p "dash" {
    tools = [zig];
    build = ''
      export CC='zig cc -target x86_64-linux-musl' CC_FOR_BUILD=clang LDFLAGS=
      ./configure --host=x86_64-linux-musl --enable-static
      make -j$NIX_BUILD_CORES
      install -D src/dash /build/out/usr/lib/nix/sh
    '';
  };
  nix = p "nix" {
    before = ''
      patch -p1 <${source "nix-curl-pause"} # drop once it is in a release
      sed -i '/dlopen(LIBNSS_DNS_SO/,+1d' src/libstore/globals.cc # glibc has had that inside since 2.34
    '';
    how = "meson";
    uses = [boehmgc boost brotli curl editline libarchive libblake3 libgit2 libseccomp libsodium lowdown nlohmann_json openssl sandbox-shell sqlite zstd];
    after = "rm -rf /build/out/nix /build/out/etc /build/out/var";
    tools = [bash bison flex cmake python toml11 coreutils];
    # its state is where every Nix has it: another place would be an empty one, and all of the store garbage
    flags = ["--localstatedir=/nix/var" "-Dunit-tests=false" "-Ddoc-gen=false" "-Dfunctional-tests=false" "-Dnix:profile-dir=share/nix/profile.d" "-Dbenchmarks=false" "-Djson-schema-checks=false" "-Dlibutil:cpuid=disabled" "-Dlibstore:sandbox-shell=/usr/lib/nix/sh" "-Dlibstore:s3-aws-auth=disabled" "-Dlibcmd:readline-flavor=editline"];
  };

  # ---- what one types, in Rust

  ripgrep = cargo "ripgrep" {flags = ["--features" "pcre2"]; uses = [pcre2];};
  fd = cargo "fd" {tools = [bash];};
  eza = cargo "eza" {tools = [cmake];};
  zoxide = cargo "zoxide" {};
  jujutsu = cargo "jujutsu" {crate = "cli"; flags = ["--bin" "jj"]; tools = [cmake perl];};
  hyperfine = cargo "hyperfine" {};
  ast-grep = cargo "ast-grep" {crate = "crates/cli"; after = "rm -f /build/out/usr/bin/sg";};
  git-absorb = cargo "git-absorb" {tools = [cmake perl];};
  onefetch = cargo "onefetch" {uses = [zstd]; tools = [cmake];};
  nh = cargo "nh" {uses = [sqlite]; crate = "crates/nh";};
  ntpd-rs = cargo "ntpd-rs" {crate = "ntpd";};
  memo = cargo "memo" {};

  sequoia-sq = cargo "sequoia-sq" {
    crate = "tool";
    uses = [openssl sqlite];
    tools = [capnproto cmake libclang];
    flags = ["--no-default-features" "--features" "crypto-openssl,dane-client"];
  };
  sequoia-sop = cargo "sequoia-sop" {uses = [openssl sqlite]; tools = [libclang]; flags = ["--no-default-features" "--features" "cli,crypto-openssl"];};
  capnproto = shared "capnproto" {uses = [openssl];};

  # ---- by the same author as this

  writ = cargo "writ" {
    uses = [pcsclite];
    # cargo installs programs only, and one of its libraries is for PAM
    after = ''
      cd /build/out/usr; mv bin/writ bin/pkttyagent; ln -s pkttyagent bin/grant; ln -s pkttyagent bin/writ-agent
      install -D /build/work/target/release/libwrit.so lib/security/pam_writ.so
    '';
  };
  quarry = go-program "quarry" {
    "github.com/JohannesKaufmann/dom" = source "go-dom";
    "github.com/JohannesKaufmann/html-to-markdown/v2" = source "go-html-to-markdown";
    "golang.org/x/net" = source "go-net";
  } {uses = [poppler];}; # its pdftotext reads what quarry fetches

  # ---- a key one touches

  libusb = p "libusb" {uses = [systemd]; tools = auto; before = "autoreconf -fi";};
  pcsclite = p "pcsclite" {
    how = "meson";
    uses = [polkit systemd];
    tools = [flex perl python];
    flags = ["-Dlibusb=false" "-Dlibudev=true" "-Dlibsystemd=true" "-Dserial=false" "-Dpolkit=true" "-Dusbdropdir=/usr/lib/pcsc/drivers" "-Dipcdir=/run/pcscd" "-Dsystemdunit=system"];
    after = "rm -rf /build/out/etc /build/out/run";
  };
  ccid = p "ccid" {how = "meson"; uses = [libusb pcsclite]; tools = [flex perl]; flags = ["-Dserial=false" "-Dudev-rules=true"];};
  swig = p "swig" {uses = [pcre2]; tools = auto ++ [bison]; before = "sh autogen.sh"; flags = ["--without-alllang" "--with-python3"];};
  yubikey-manager = python-program "yubikey-manager" "ykman" "ykman._cli.__main__" "main" ["cffi" "click" "cryptography" "fido2" "jaraco-classes" "jaraco-context" "jaraco-functools" "jeepney" "keyring" "more-itertools" "pycparser" "python-dateutil" "python-pskc" "secretstorage"] {
    uses = [pcsclite];
    tools = [swig];
    also = ''
      cp -r ${source "py-pyscard"} /build/pyscard; chmod -R u+w /build/pyscard; cd /build/pyscard/src/smartcard/scard 2>/dev/null || cd /build/pyscard/smartcard/scard
      swig -python -outdir . -DPCSCLITE -o scard_wrap.c scard.i
      clang -O2 -fPIC -shared -DVER_PRODUCTVERSION=2,3,2,0000 -DVER_PRODUCTVERSION_STR=2.3.2 -DPCSCLITE=1 -I/usr/include/PCSC -I/usr/lib/python-release/include/python3.15 helpers.c winscarddll.c scard_wrap.c -o _scard.abi3.so -lpcsclite
      cp -r .. /build/out/usr/lib/yubikey-manager/smartcard
    '';
  };
  b4 = python-program "b4" "b4" "b4.command" "cmd" ["certifi" "cffi" "charset-normalizer" "dkimpy" "dnspython" "git-filter-repo" "idna" "patatt" "pycparser" "pynacl" "requests" "urllib3"] {uses = [git];};

  # ---- and in C and C++

  jq = p "jq" {uses = [oniguruma]; flags = ["--with-oniguruma=/usr" "--disable-docs"];};
  file = p "file" {uses = [bzip2 xz zstd]; flags = ["--disable-libseccomp"];};
  socat = p "socat" {uses = [openssl readline]; environment.CFLAGS = "-O2 -Wno-error";};
  strace = p "strace" {flags = ["--enable-mpers=no" "--enable-bundled=yes" "--without-libdw" "--without-libunwind"];};
  gdb = p "gdb" {
    # clang hands Ada to gcc, which is clang here, and so on until there is no memory left
    environment = {acx_cv_cc_gcc_supports_ada = "no"; LDFLAGS = "-Wl,--undefined-version -Wl,--as-needed -latomic";};
    uses = [expat gmp libatomic mpfr ncurses python-release readline xz zstd];
    tools = [bash bison file flex pkgconf];
    # it asks Python where Python is, and this one only knows where it was made
    before = ''
      cat >/build/where <<'END'
      #!/usr/bin/sh
      at=/usr/lib/python-release
      case $2 in --includes) echo -I$at/include/python3.15 ;; --ldflags) echo -L$at/lib -lpython3.15 -lm ;; *) echo $at ;; esac
      END
      chmod +x /build/where; export MAKEINFO=true
      sed -i 's|<ncursesw\?/|<|' gdb/gdb_curses.h # what Python says of the machine it was made on is not so here
    '';
    flags = ["--with-system-readline" "--with-system-zlib" "--with-python=/build/where" "--with-separate-debug-dir=/usr/lib/debug" "--disable-nls" "--disable-werror" "--disable-sim" "--disable-gprofng" "--disable-ld" "--disable-gas" "--disable-binutils" "--disable-gprof"];
    after = "rm -rf /build/out/usr/include /build/out/usr/lib/bfd-plugins /build/out/usr/lib/lib*";
  };
  patchelf = p "patchelf" {};
  slang = p "slang" {uses = [ncurses]; build = "./configure --prefix=/usr --without-pcre --without-onig --without-png --without-z --without-iconv; make -j1 elf; make install-elf DESTDIR=/build/out; rm -rf /build/out/etc /build/out/usr/etc";};
  libtraceevent = lean "libtraceevent" {before = "sed -i \"/^if get_option('doc')/,/^endif/d\" meson.build";};
  perf = p "slang" {
    name = "perf";
    inherit (sources.linux) version;
    source = source "linux";
    uses = [elfutils libcap libtraceevent openssl slang xz zstd];
    tools = [bash bison flex perl pkgconf python coreutils findutils];
    build = ''
      make -C tools/perf -j$NIX_BUILD_CORES install-bin LLVM=1 HOSTCC=clang HOSTLD=ld.lld prefix=/usr lib=lib DESTDIR=/build/out WERROR=0 PYTHON=python3 NO_LIBPERL=1 NO_LIBPYTHON=1 NO_LIBNUMA=1 NO_LIBUNWIND=1 NO_LIBBABELTRACE=1 NO_LIBLLVM=1 NO_SDT=1 NO_LIBPFM4=1 NO_LIBDEBUGINFOD=1 NO_CAPSTONE=1 NO_GTK2=1 BUILD_BPF_SKEL=0
      rm -rf /build/out/etc /build/out/usr/etc /build/out/usr/lib/examples /build/out/usr/lib/perf/examples /build/out/usr/share/bash-completion
    '';
  };
  valgrind = p "valgrind" {tools = [perl]; flags = ["--enable-only64bit"];};
  tcpdump = p "tcpdump" {uses = [libpcap openssl];};
  wireshark = p "wireshark" {
    how = "cmake";
    uses = [c-ares glib libgcrypt libpcap libxml2 nghttp2 pcre2 speexdsp zstd brotli];
    tools = [python flex perl];
    flags = ["-DBUILD_wireshark=OFF" "-DBUILD_stratoshark=OFF" "-DENABLE_LUA=OFF" "-DENABLE_GNUTLS=OFF" "-DENABLE_NETLINK=OFF" "-DENABLE_KERBEROS=OFF" "-DENABLE_WERROR=OFF" "-DVCSVERSION_OVERRIDE=chain"];
  };
  time = p "time" {environment.CFLAGS = "-O2 -std=gnu17";};
  bind = p "bind" {
    uses = [libcap libidn2 liburcu libuv nghttp2 openssl];
    tools = [pkgconf perl];
    flags = ["--with-libidn2" "--without-lmdb" "--without-gssapi" "--without-json-c" "--without-libxml2" "--disable-geoip"];
    # only what asks, not what answers
    after = ''
      cd /build/out; rm -rf etc var usr/include usr/lib/bind usr/share/man/man8
      cd usr/bin; for f in *; do case $f in dig | host | nslookup | nsupdate | delv) ;; *) rm $f ;; esac; done
    '';
  };
  mtr = p "mtr" {uses = [ncurses libcap]; tools = auto; before = "sed -i '/^install-exec-hook:/,/^$/d' Makefile.am; echo ${sources.mtr.version} >.tarball-version; autoreconf -fi"; flags = ["--without-gtk" "--without-jansson"];};
  imagemagick = p "imagemagick" {
    uses = [bzip2 cairo fontconfig freetype lcms2 libheif libjpeg-turbo libjxl libpng libraw libtiff libwebp libxml2 openjpeg pango xz zstd];
    tools = [pkgconf perl];
    flags = ["--with-modules=no" "--with-magick-plus-plus=no" "--with-perl=no" "--with-x=no" "--with-gslib=no" "--with-pango=yes" "--with-fontconfig=yes" "--disable-docs"];
    after = "rm -rf /build/out/usr/etc.old; mkdir -p /build/out/usr/share/ImageMagick-7; [ ! -d /build/out/etc ] || mv /build/out/etc/ImageMagick-7/* /build/out/usr/share/ImageMagick-7/; rm -rf /build/out/etc";
  };
  graphviz = p "graphviz" {
    uses = [cairo expat fontconfig libtool pango];
    tools = [bison flex perl pkgconf python];
    flags = ["--without-x" "--without-qt" "--without-gtk" "--without-gts" "--disable-swig"];
    after = "GVBINDIR=/build/out/usr/lib/graphviz LD_LIBRARY_PATH=/build/out/usr/lib /build/out/usr/bin/dot -c";
  };
  kissat = p "kissat" {build = "./configure; make -j$NIX_BUILD_CORES; install -D build/kissat /build/out/usr/bin/kissat";};
  cadical = p "cadical" {build = "./configure; make -j$NIX_BUILD_CORES; mkdir -p /build/out/usr/bin; cp build/cadical build/mobical /build/out/usr/bin/";};
  pciutils = p "pciutils" {
    uses = [hwdata kmod];
    tools = [pkgconf];
    how = "make";
    flags = ["PREFIX=/usr" "SBINDIR=/usr/bin" "SHARED=yes" "ZLIB=no" "DNS=yes" "LIBKMOD=yes" "HWDB=no" "IDSDIR=/usr/share/hwdata" "CC=clang" "STRIP="];
    after = "make install-lib DESTDIR=/build/out PREFIX=/usr SBINDIR=/usr/bin SHARED=yes ZLIB=no IDSDIR=/usr/share/hwdata; rm -r /build/out/usr/share/hwdata"; # hwdata has that
  };
  psmisc = p "psmisc" {uses = [ncurses]; flags = ["--disable-nls" "--disable-selinux"];};
  unzip = p "unzip" {
    build = ''
      make -f unix/Makefile generic CC='clang -std=gnu89 -w' LOCAL_UNZIP='-DUNICODE_SUPPORT -DUNICODE_WCHAR -DUTF8_MAYBE_NATIVE'
      make -f unix/Makefile install prefix=/build/out/usr MANDIR=/build/out/usr/share/man/man1
    '';
  };
  wl-clipboard = p "wl-clipboard" {how = "meson"; uses = [wayland]; tools = [wayland-protocols]; flags = ["-Dzshcompletiondir=no" "-Dfishcompletiondir=no"];};
  whois = p "whois" {uses = [libidn2 libxcrypt]; tools = [perl pkgconf]; build = "make -j$NIX_BUILD_CORES CC=clang HAVE_ICONV=1 whois mkpasswd; make install-whois install-mkpasswd BASEDIR=/build/out prefix=/usr";};
  btop = p "btop" {how = "make"; flags = ["PREFIX=/usr" "CXX=clang++" "QUIET=true"]; tools = [coreutils]; before = "sed -i '/^string Fx::reset = /s/reset_base/\"\\\\x1b[0m\"/' src/btop_theme.cpp";};
  passt = p "passt" {how = "make"; flags = ["prefix=/usr" "VERSION=${sources.passt.version}"]; tools = [bash coreutils glibc-extra];};
  physlock = p "physlock" {uses = [pam systemd]; build = "make CC=clang PREFIX=/usr HAVE_SYSTEMD=1 version=${sources.physlock.version} -j$NIX_BUILD_CORES; install -D physlock /build/out/usr/bin/physlock; install -Dm644 physlock.1 /build/out/usr/share/man/man1/physlock.1";};
  aspell = p "aspell" {tools = [perl]; flags = ["--disable-nls" "--disable-curses" "--enable-pkgdatadir=/usr/lib/aspell-0.60" "--enable-pkglibdir=/usr/lib/aspell-0.60"]; uses = [ncurses];};
  aspell-en = p "aspell-en" {uses = [aspell]; tools = [which]; build = "./configure; make -j$NIX_BUILD_CORES; make install DESTDIR=/build/out";};
  squashfs-tools = p "squashfs-tools" {build = "make -C squashfs-tools -j$NIX_BUILD_CORES CC=clang XZ_SUPPORT=1 ZSTD_SUPPORT=1 LZO_SUPPORT=0 LZ4_SUPPORT=0; mkdir -p /build/out/usr/bin; cp squashfs-tools/mksquashfs squashfs-tools/unsquashfs /build/out/usr/bin/"; uses = [xz zstd];};
  msmtp = p "msmtp" {uses = [libidn2 openssl]; tools = [pkgconf]; flags = ["--with-tls=openssl" "--disable-nls" "--without-libsecret" "--without-libgsasl"]; after = "cp scripts/msmtpq/msmtpq scripts/msmtpq/msmtp-queue /build/out/usr/bin/";};
  groff = p "groff" {tools = [perl bison]; flags = ["--without-x" "--with-doc=no"]; environment.CFLAGS = "-O2 -std=gnu17";};
  man-db = p "man-db" {uses = [gdbm groff less libpipeline]; tools = [flex pkgconf]; flags = ["--disable-nls" "--disable-setuid" "--disable-cache-owner" "--with-config-file=/usr/lib/man_db.conf" "--with-systemdtmpfilesdir=/usr/lib/tmpfiles.d" "--with-systemdsystemunitdir=/usr/lib/systemd/system" "--with-pager=less"];};
  # the nc that OpenBSD has; LibreSSL itself stays inside of it
  netcat = p "libressl" {how = "cmake"; flags = ["-DLIBRESSL_APPS=ON" "-DENABLE_NC=ON" "-DLIBRESSL_TESTS=OFF" "-DBUILD_SHARED_LIBS=OFF"]; after = "cd /build/out/usr; mv bin/nc /build/nc; rm -rf /build/out/etc bin lib include share; mkdir bin; mv /build/nc bin/";};
  xxd = p "vim" {build = "mkdir -p /build/out/usr/bin; clang -O2 -DUNIX -o /build/out/usr/bin/xxd src/xxd/xxd.c";};
  fetch = p "fetch" {uses = [pciutils]; how = "make"; flags = ["PREFIX=/usr" "CC=clang"];};
}
