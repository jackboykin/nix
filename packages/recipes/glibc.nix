# What glibc has beside its libraries: character sets, its programs, locales.
# Its makefiles build all of it once more, but the libraries stay those of ground
{
  p, # NAME, and what is special about it: a package
  ...
}: self:
with self; {
  glibc-extra = p "glibc-extra" {
    uses = [bash]; # for ldd. localedef wants a gzip as well: any will do
    tools = [bison gawk python sed coreutils grep];
    environment.CFLAGS = "-O2"; # it knows by itself which of its files can be checked
    build = ''
      mkdir made /build/all
      cd made
      export libc_cv_slibdir=/usr/lib libc_cv_rtlddir=/usr/lib libc_cv_complocaledir=/usr/lib/locale
      ../configure --prefix=/usr --libdir=/usr/lib --bindir=/usr/bin --sbindir=/usr/bin --sysconfdir=/etc --localstatedir=/var --disable-werror --disable-nscd --enable-kernel=7.0
      make -j$NIX_BUILD_CORES setjmp/subdir_lib # debug reads a header this makes, and does not say so
      make -j$NIX_BUILD_CORES
      make install DESTDIR=/build/all
      cd /build/all/usr
      mkdir -p /build/out/usr/bin /build/out/usr/lib/locale /build/out/usr/share
      for n in getconf getent iconv ldd locale localedef; do mv bin/$n /build/out/usr/bin/; done
      mv lib/gconv /build/out/usr/lib/
      mv share/i18n /build/out/usr/share/
      sed -i 's|^RTLDLIST=.*|RTLDLIST=/usr/lib/ld-linux-x86-64.so.2|' /build/out/usr/bin/ldd
    '';
    # run here with the libc of ground, which so has to have all they ask for
    after = ''
      export PATH=/build/out/usr/bin:$PATH I18NPATH=/build/out/usr/share/i18n
      /build/work/made/iconv/iconvconfig --prefix=/build/out
      for l in C en_US; do localedef --prefix=/build/out -i $l -f UTF-8 $l.UTF-8; done
    '';
  };
}
