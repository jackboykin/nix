# What a recipe has to say differently on the Mac: by its name, and of what it said
source: self:
with self; let
  inherit (builtins) filter replaceStrings;
  more = flags: was: {flags = was.flags or [] ++ flags;};
  less = gone: was: {flags = filter (f: !(builtins.elem f gone)) was.flags;};
  # the same build, with some words changed
  say = from: to: was: {build = replaceStrings from to was.build;};
  say' = from: to: was: {flags = map (replaceStrings from to) was.flags;};
  nothing = _: {before = "";};
in {
  # The first commands are in the ground of everything here, and OpenSSL under much of it. So these stay as they were built:
  # what they can do more on orion would build all of it again. Drop with the next change of Apple's compiler
  coreutils = say' ["kill,uptime"] ["kill,uptime,groups"];
  sed = _: {uses = []; flags = ["--disable-nls" "--disable-acl"];};
  grep = _: {uses = []; tools = [make]; flags = ["--disable-nls" "--disable-perl-regexp"];};
  gawk = _: {uses = []; flags = ["--disable-nls" "--without-mpfr"];};
  patch = _: {uses = []; flags = ["--disable-xattr"];};
  ninja = nothing; # its patch asks Linux how much there is to do
  bash = nothing;
  tar = _: {environment.LIBS = "-liconv";};
  openssl = say ["linux-x86_64" "shared no-tests" "install_sw install_man_docs" "rm -r /build/out/usr/share/man/man3\n"] ["darwin64-arm64-cc" "shared no-tests no-docs" "install_sw" ""];
  sqlite = less ["--soname=legacy"]; # as Linux has always called it
  libfido2 = more ["-DNFC_LINUX=OFF"];
  openssh = was: {
    flags = was.flags ++ ["--with-ssl-dir=${openssl}"];
    after = was.after + "\nrm -f /build/out/usr/bin/sshd";
  };
  git = was: let
    flags = was.flags ++ ["NO_FINK=1" "NO_DARWIN_PORTS=1" "NO_HOMEBREW=1" "SHELL_PATH=/bin/sh"];
  in {
    inherit flags;
    after =
      ''
        make -C contrib/credential/osxkeychain ${builtins.concatStringsSep " " (map (f: "'${f}'") flags)}
        install -m 755 contrib/credential/osxkeychain/git-credential-osxkeychain /build/out/usr/bin/
      ''
      + was.after;
  };
  writ = _: {
    after = ''
      cd /build/out/usr; mv bin/writ bin/pkttyagent; ln -s pkttyagent bin/grant; ln -s pkttyagent bin/writ-agent
      install -D /build/work/target/release/libwrit.dylib lib/pam/pam_writ.so
    '';
  };
  rex = _: {
    build = ''
      llvm-strip() { :; }
      mkdir -p /build/out/usr/bin; cd /build/out/usr
      install -m 755 ${source "rex"}/rex* bin/; ln -s rex bin/rex-open
      for name in x/xterm-rex 78/xterm-rex r/rex 72/rex; do install -Dm644 ${source "rex-nix"}/xterm-rex.bin share/terminfo/$name; done
      install -Dm644 ${source "rex-nix"}/50-rex.conf share/rex/ssh_config.d/50-rex.conf
    '';
  };
  pi = _: {uses = [fd ripgrep];};
  # of its libraries those Nix takes
  boost = was: {
    uses = [bzip2 xz zstd];
    build = replaceStrings ["--without-python --without-graph_parallel --without-mpi" "./b2 install "] ["--with-container --with-context --with-coroutine --with-iostreams --with-url" "./b2 install linkflags=$LDFLAGS linkflags=-Wl,-rpath,/usr/lib "] was.build;
  };
  nix = was: {
    flags = filter (f: builtins.match ".*sandbox-shell.*" f == null) was.flags;
    after = "rm -rf /build/out/nix/var /build/out/etc /build/out/var"; # and not all of /nix, as that is where it is
  };
  go = was: {build = was.build + "\nrm /build/out/usr/lib/go/src/*.rc";}; # for a shell of Plan 9
  # its dictionaries have to be in its own place
  aspell = _: {
    environment.LIBS = "-lncurses";
    after = ''
      export PATH=/build/out/usr/bin:$PATH
      cp -r ${source "aspell-en"} /build/words; chmod -R u+w /build/words; cd /build/words
      printf 'dict-dir /build/out/usr/lib/aspell-0.60\ndata-dir /build/out/usr/lib/aspell-0.60\n' >/build/aspell.conf
      ASPELL_CONF="per-conf /build/aspell.conf" ./configure
      make dictdir=/build/out/usr/lib/aspell-0.60 datadir=/build/out/usr/lib/aspell-0.60 install
    '';
  };

  libwebp = _: {uses = [libpng libjpeg-turbo];}; # giflib is for its makers' programs, and nobody here has those
  x265 = say ["-DCMAKE_BUILD_TYPE=Release"] ["-DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_NAME_DIR=/usr/lib"];
  lame = was: {uses = []; flags = was.flags ++ ["--disable-decoder"];};
  libvorbis = _: {before = "sed -i 's/-force_cpusubtype_ALL//' configure";};

  # ---- what Apple has for it is enough: names with letters of all kinds, and where the fonts are
  curl = was: {uses = [brotli nghttp2 openssl zstd]; flags = was.flags ++ ["--with-apple-idn" "--without-libpsl"];};
  msmtp = was: {uses = [openssl]; flags = was.flags ++ ["--without-libidn"];};
  harfbuzz = was: {uses = [freetype]; flags = map (replaceStrings ["glib=enabled" "icu=enabled"] ["glib=disabled" "icu=disabled"]) was.flags;};
  libass = was: {uses = [freetype fribidi harfbuzz]; flags = was.flags ++ ["--disable-fontconfig"];};

  # ---- film, by Apple's own decoders and Vulkan on top of Metal
  libplacebo = was: {flags = was.flags ++ ["-Db_lto=true" "-Db_lto_mode=thin"];};
  ffmpeg = was: {
    uses = [dav1d lame lcms2 libplacebo libvorbis libwebp libxml2 openssl opus soxr svt-av1 vulkan-loader x264 x265 zimg libass];
    build =
      replaceStrings [" --enable-libopenjpeg" "--enable-alsa --enable-libfontconfig --enable-libfreetype --enable-libfribidi --enable-libharfbuzz --enable-libpulse --enable-libqrencode --enable-librsvg --enable-libtesseract" "--disable-doc" "--enable-vaapi" "--enable-libdrm" "--ar=llvm-ar --nm=llvm-nm --ranlib=llvm-ranlib --strip=llvm-strip"]
      ["" "" "--disable-doc --disable-autodetect --disable-indevs --disable-outdevs --enable-indev=lavfi --disable-iconv" "--enable-videotoolbox" "--enable-audiotoolbox --extra-ldsoflags=-Wl,-rpath,${vulkan-loader}/lib --install-name-dir=/usr/lib" ""]
      was.build;
  };
  mpv = was: {
    uses = [curl ffmpeg lcms2 libarchive libass libjpeg-turbo libplacebo luajit uchardet vulkan-loader zimg];
    tools = was.tools ++ [xcrun];
    flags =
      filter (f: builtins.match ".*(dmabuf|pipewire|vaapi|wayland).*" f == null) was.flags
      ++ ["-Dgl=disabled"]
      ++ map (o: "-D${o}=enabled") ["cocoa" "coreaudio" "avfoundation" "macos-10-15-4-features" "macos-11-features" "macos-11-3-features" "macos-12-features" "macos-media-player" "swift-build" "videotoolbox-pl"];
    after = ''
      cd /build/work; python3 TOOLS/osxbundle.py -s /build/made/mpv
      mkdir -p /build/out/usr/Applications; mv /build/made/mpv.app /build/out/usr/Applications/; find /build/out/usr/Applications -name .gitkeep -delete
      printf '#!/bin/sh\nexec %s "$@"\n' /usr/Applications/mpv.app/Contents/MacOS/mpv >/build/out/usr/bin/mpv
    '';
  };
  uosc = was: {build = replaceStrings ["bin/ziggy-darwin $" "chmod 755 $to/mpv/scripts/uosc/bin/ziggy-linux"] ["bin/ziggy-linux $" "chmod 755 $to/mpv/scripts/uosc/bin/ziggy-darwin"] was.build;};
}
