# What everything else is built with, and a system up to its login
{
  p, # NAME, and what is special about it: a package
  plain,
  pure,
  sources,
  ...
}: self:
with self; {
  make = plain;
  pkgconf = p "pkgconf" {after = "ln -s pkgconf /build/out/usr/bin/pkg-config";};
  m4 = p "m4" {};
  bison = p "bison" {uses = [m4];};
  flex = p "flex" {
    uses = [m4];
    # it was released before compilers minded
    environment.CFLAGS = "-O2 -Wno-implicit-function-declaration -D_GNU_SOURCE";
  };
  gperf = p "gperf" {};

  perl = p "perl" {
    build = ''
      ./Configure -des -Dprefix=/usr -Dvendorprefix=/usr -Dcc=clang -Dld=clang -Dusethreads -Duseshrplib -Dman1dir=/usr/share/man/man1 -Dman3dir=/usr/share/man/man3 -Dcf_by=chain -Dmyhostname=chain -Dperladmin=chain
      make -j$NIX_BUILD_CORES
      make install DESTDIR=/build/out
    '';
    after = "chmod -R u+w /build/out; rm -rf /build/out/usr/share/man/man3";
  };
  expat = p "expat" {flags = ["--without-docbook"];};
  libffi = p "libffi" {};
  python = p "python" {
    uses = [expat libffi];
    tools = [pkgconf];
    flags = ["--with-system-expat" "--without-ensurepip" "--disable-test-modules" ];
    after = "ln -s python3 /build/out/usr/bin/python";
  };
  # less than all of the machine is as much as there is room for, as with make -l
  ninja = p "ninja" {
    tools = [python];
    before = "patch -p1 <${../patches/ninja-machine.patch}";
    build = ''
      python3 configure.py --bootstrap
      install -D ninja /build/out/usr/bin/ninja
    '';
  };
  markupsafe = pure "markupsafe" "src/markupsafe" [];
  jinja2 = pure "jinja2" "src/jinja2" [markupsafe];
  meson = p "meson" {
    uses = [python ninja];
    build = ''
      mkdir -p /build/out/usr/lib/python3.14/site-packages /build/out/usr/bin
      cp -r mesonbuild /build/out/usr/lib/python3.14/site-packages/
      sed 1s,.*,#!/usr/bin/python3, meson.py >/build/out/usr/bin/meson
      chmod +x /build/out/usr/bin/meson
    '';
  };

  libcap = p "libcap" {
    tools = [bash];
    how = "make";
    flags = ["prefix=/usr" "lib=lib" "GOLANG=no" "PAM_CAP=no" "BUILD_CC=clang" "CC=clang" "RAISE_SETFCAP=no"];
    after = "rm -f /build/out/usr/lib/*.a";
  };
  libxcrypt = p "libxcrypt" {
    tools = [perl pkgconf];
    flags = ["--enable-hashes=strong,glibc" "--enable-obsolete-api=no" "--disable-failure-tokens" "--disable-werror"];
  };
  zstd = p "zstd" {
    how = "make";
    flags = ["PREFIX=/usr" "LIBDIR=/usr/lib"];
    after = "rm -f /build/out/usr/lib/*.a";
  };
  ncurses = p "ncurses" {
    flags = ["--with-shared" "--without-debug" "--without-ada" "--without-tests" "--enable-widec" "--enable-pc-files" "--with-pkg-config-libdir=/usr/lib/pkgconfig" "--with-termlib" "--with-cxx-shared" "--mandir=/usr/share/man"];
    after = ''
      for l in ncurses tinfo panel menu form; do ln -sf lib''${l}w.so /build/out/usr/lib/lib$l.so; done
      rm -f /build/out/usr/lib/*.a
    '';
  };
  readline = p "readline" {uses = [ncurses]; flags = ["--with-shared-termcap-library" "--with-curses"];};
  bash = p "bash" {
    uses = [ncurses readline];
    flags = ["--with-installed-readline" "--without-bash-malloc" "--disable-nls" "--with-curses"];
    environment.CFLAGS = "-O2 -std=gnu17";
    before = "patch -p1 <${../patches/bash.patch}"; # a line typed is a request
  };
  libseccomp = p "libseccomp" {tools = [gperf];};
  coreutils = p "coreutils" {
    uses = [libcap];
    flags = ["--disable-nls" "--without-openssl" "--enable-no-install-program=kill,uptime,groups"];
  };
  kmod = p "kmod" {
    how = "meson";
    uses = [zstd];
    tools = [coreutils];
    flags = ["-Dmanpages=false" "-Ddocs=false" "-Dxz=disabled" "-Dzlib=enabled" "-Dopenssl=disabled" "-Dbashcompletiondir=no" "-Dfishcompletiondir=no" "-Dzshcompletiondir=no"];
  };
  pam = p "pam" {
    how = "meson";
    uses = [libxcrypt];
    tools = [flex bison];
    flags = ["-Ddocs=disabled" "-Di18n=disabled" "-Daudit=disabled" "-Deconf=disabled" "-Dlogind=disabled" "-Delogind=disabled" "-Dselinux=disabled" "-Dnis=disabled" "-Dexamples=false" "-Dxtests=false" "-Dpam_userdb=disabled" "-Dvendordir=/usr/lib/pam-vendor" "-Dsecuredir=/usr/lib/security"];
  };
  util-linux = p "util-linux" {
    uses = [ncurses pam libxcrypt libcap];
    tools = [pkgconf bash];
    flags = ["--without-python" "--without-systemd" "--without-udev" "--disable-nls" "--disable-makeinstall-chown" "--disable-makeinstall-setuid" "--disable-liblastlog2" "--disable-pam-lastlog2" "--with-systemdsystemunitdir=no" "--with-bashcompletiondir=no" "--disable-asciidoc" "--disable-poman" "--without-tinfo"];
  };

  openssl = p "openssl" {
    tools = [perl];
    build = ''
      perl ./Configure linux-x86_64 --prefix=/usr --openssldir=/etc/ssl --libdir=lib shared no-tests no-docs
      make -j$NIX_BUILD_CORES
      make install_sw DESTDIR=/build/out
      rm -f /build/out/usr/lib/*.a
    '';
  };
  systemd = p "systemd" {
    how = "meson";
    uses = [util-linux libxcrypt kmod pam libseccomp zstd openssl libcap cryptsetup tpm2-tss];
    tools = [gperf jinja2 bash coreutils perl pyelftools libudev];
    flags = [
      "-Dmode=release" "-Dtests=false" "-Dman=disabled" "-Dhtml=disabled" "-Dtranslations=false" "-Dinstall-sysconfdir=false" "-Dcreate-log-dirs=false" "-Dbashcompletiondir=no" "-Dzshcompletiondir=no"
      "-Drpmmacrosdir=no" "-Dxinitrcdir=no" "-Dsshconfdir=no" "-Dsshdconfdir=no" "-Dshellprofiledir=no" "-Ddefault-user-shell=/usr/bin/bash" "-Ddefault-dnssec=no" "-Dsplit-bin=false" "-Dpamconfdir=/usr/lib/pam.d"
      "-Dbootloader=enabled" "-Dbpf-framework=disabled" "-Defi=true" "-Dlibc=glibc" "-Dversion-tag=${sources.systemd.version}" "-Dtime-epoch=1798000000" "-Dopenssl=enabled" "-Dpam=enabled" "-Dlibcrypt=enabled" "-Dseccomp=enabled" "-Dkmod=enabled" "-Dblkid=enabled" "-Dzstd=enabled"
      "-Dsysupdate=disabled" "-Dimportd=disabled" "-Dremote=disabled" "-Dhomed=disabled" "-Dportabled=false" "-Dvmspawn=disabled" "-Dukify=enabled" "-Dkernel-install=false" "-Dldconfig=false" "-Dgshadow=false" "-Dcompat-sysv-interfaces=false"
      # an encrypted root, and what starts from the firmware
      "-Dlibcryptsetup=enabled" "-Dlibcryptsetup-plugins=enabled" "-Dtpm2=enabled"
      "-Dsbat-distro=chain" "-Dsbat-distro-summary=chain" "-Dsbat-distro-generation=1" "-Dsbat-distro-pkgname=systemd" "-Dsbat-distro-version=${sources.systemd.version}" "-Dsbat-distro-url=https://systemd.io"
      # what comes to life by itself, and nobody here asks for
      "-Dmachined=false" "-Dnsresourced=false" "-Dmountfsd=false" "-Dsysext=false" "-Drepart=disabled" "-Dfirstboot=false" "-Dstoragetm=false" "-Dquotacheck=false" "-Dbinfmt=false" "-Dsysinstall=false"
    ];
    before = "patch -p1 <${../patches/systemd.patch}"; # units, and what a user starts, are of the newest view
    after = "rm -r /build/out/usr/share/factory/etc/nsswitch.conf /build/out/usr/lib/systemd/boot/hwids"; # ours is in system/settings
  };
  dbus-broker = p "dbus-broker" {
    before = "patch -p1 <${../patches/dbus-broker.patch}"; # so are the services it can start
    how = "meson";
    uses = [expat systemd];
  };
}
