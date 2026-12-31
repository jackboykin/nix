# Sound, pictures and film
{
  p, # NAME, and what is special about it: a package
  lean,
  shared,
  source,
  crates,
  ...
}: self:
with self; let
  c = name: more: shared name (more // {flags = ["-DCMAKE_SKIP_INSTALL_RPATH=ON" "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"] ++ (more.flags or []);});
  auto = [autoconf automake libtool gettext m4 perl pkgconf];
  off = map (o: "-D${o}=OFF");
in {
  # ---- sound

  libogg = p "libogg" {};
  libvorbis = p "libvorbis" {uses = [libogg]; tools = [pkgconf]; before = "sed -i 's/-mno-ieee-fp//' configure"; flags = ["--disable-docs" "--disable-examples"];};
  flac = c "flac" {uses = [libogg]; flags = off ["BUILD_EXAMPLES" "BUILD_TESTING" "BUILD_DOCS" "INSTALL_MANPAGES"];};
  opus = lean "opus" {flags = ["-Dasm=disabled" "-Dintrinsics=enabled" "-Drtcd=enabled"];};
  lame = p "lame" {tools = [nasm pkgconf]; flags = ["--enable-nasm" "--disable-frontend" "--disable-decoder" "--disable-gtktest"];};
  mpg123 = p "mpg123" {tools = [pkgconf]; flags = ["--enable-components=libmpg123"];};
  libsndfile = c "libsndfile" {tools = [python]; uses = [flac libvorbis opus lame mpg123]; flags = off ["BUILD_PROGRAMS" "BUILD_EXAMPLES" "ENABLE_CPACK" "INSTALL_MANPAGES"];};
  soxr = c "soxr" {flags = off ["BUILD_TESTS" "BUILD_EXAMPLES" "WITH_OPENMP"];};
  utfcpp = c "utfcpp" {};
  taglib = c "taglib" {tools = [utfcpp];};
  # only what programs talk to a sound server with: the server is PipeWire
  libpulse = p "pulseaudio" {
    how = "meson";
    uses = [libsndfile glib dbus];
    tools = [m4 gettext perl];
    flags = ["-Dauto_features=disabled" "-Ddaemon=false" "-Ddoxygen=false" "-Dman=false" "-Dtests=false" "-Dglib=enabled" "-Ddbus=enabled" "-Dbashcompletiondir=no" "-Dzshcompletiondir=no"];
    after = "rm -r /build/out/etc";
  };
  pipewire = lean "pipewire" {
    uses = [alsa-lib dbus systemd ncurses readline libsndfile glib];
    flags = [
      "-Dalsa=enabled" "-Dpipewire-alsa=enabled" "-Dv4l2=enabled" "-Dudev=enabled" "-Dudevrulesdir=/usr/lib/udev/rules.d" "-Dlibsystemd=enabled" "-Dlogind=enabled" "-Dsystemd-user-service=enabled"
      "-Dsndfile=enabled" "-Dpw-cat=enabled" "-Dreadline=enabled" "-Dgsettings=enabled" "-Dflatpak=enabled"
      "-Dpipewire-jack=disabled" "-Dpipewire-v4l2=disabled" "-Dexamples=disabled" "-Dtests=disabled" "-Dsession-managers=[]" "-Drlimits-install=false"
    ];
  };
  lua = p "lua" {
    build = ''
      cd src
      clang $CFLAGS -DLUA_COMPAT_5_3 -DLUA_USE_LINUX -fPIC -shared -Wl,-soname,liblua.so.5.4 -o liblua.so.5.4 $(ls *.c | grep -v '^luac\?\.c$') -lm -ldl
      ln -s liblua.so.5.4 liblua.so
      clang $CFLAGS -DLUA_COMPAT_5_3 -DLUA_USE_LINUX -o lua lua.c liblua.so -lm
      to=/build/out/usr
      mkdir -p $to/bin $to/include $to/lib/pkgconfig
      cp lua $to/bin/
      cp -P liblua.so* $to/lib/
      cp lua.h luaconf.h lualib.h lauxlib.h lua.hpp $to/include/
      printf 'Name: Lua\nDescription: Lua\nVersion: 5.4\nLibs: -llua -lm\n' >$to/lib/pkgconfig/lua.pc
      ln -s lua.pc $to/lib/pkgconfig/lua5.4.pc
    '';
  };
  wireplumber = lean "wireplumber" {
    uses = [pipewire lua glib systemd];
    tools = [gettext];
    flags = ["-Dsystem-lua=true" "-Dsystemd=enabled" "-Dtests=false" "-Ddbus-tests=false"];
  };
  libcanberra = p "libcanberra" {
    uses = [libvorbis libpulse libtool];
    tools = [pkgconf];
    flags = ["--disable-gtk" "--disable-gtk3" "--disable-gstreamer" "--disable-alsa" "--disable-oss" "--disable-tdb" "--disable-udev" "--enable-pulse" "--disable-lynx" "--disable-gtk-doc"];
  };

  # ---- pictures

  brotli = c "brotli" {};
  highway = c "highway" {flags = off ["HWY_ENABLE_TESTS" "HWY_ENABLE_EXAMPLES" "HWY_ENABLE_CONTRIB"];};
  giflib = p "giflib" {
    build = "make shared-lib; make install-include PREFIX=/usr DESTDIR=/build/out; d=/build/out/usr/lib; mkdir -p $d; cp libgif.so $d/libgif.so.7; ln -s libgif.so.7 $d/libgif.so";
  };
  libdeflate = c "libdeflate" {flags = off ["LIBDEFLATE_BUILD_STATIC_LIB" "LIBDEFLATE_BUILD_GZIP"];};
  libwebp = c "libwebp" {uses = [libpng libjpeg-turbo]; flags = off (map (t: "WEBP_BUILD_${t}") ["ANIM_UTILS" "GIF2WEBP" "IMG2WEBP" "VWEBP" "WEBPINFO" "WEBPMUX" "EXTRAS"]);};
  libtiff = c "libtiff" {uses = [libjpeg-turbo libdeflate libwebp zstd]; flags = off ["tiff-tools" "tiff-tests" "tiff-contrib" "tiff-docs" "lzma" "jbig" "lerc"];};
  openjpeg = c "openjpeg" {flags = off ["BUILD_CODEC" "BUILD_STATIC_LIBS"];};
  libjxl = c "libjxl" {
    uses = [brotli highway lcms2];
    flags =
      off (map (t: "JPEGXL_${t}") ["ENABLE_TOOLS" "ENABLE_DOXYGEN" "ENABLE_MANPAGES" "ENABLE_BENCHMARK" "ENABLE_EXAMPLES" "ENABLE_JNI" "ENABLE_SJPEG" "ENABLE_OPENEXR" "ENABLE_SKCMS" "BUNDLE_LIBPNG"])
      ++ map (t: "-DJPEGXL_FORCE_SYSTEM_${t}=ON") ["BROTLI" "LCMS2" "HWY"];
  };
  libde265 = c "libde265" {flags = off ["ENABLE_SDL" "ENABLE_DECODER"];};
  libheif = c "libheif" {
    uses = [libde265 dav1d libwebp];
    flags = off ["ENABLE_PLUGIN_LOADING" "WITH_EXAMPLES" "WITH_GDK_PIXBUF" "BUILD_DOCUMENTATION" "WITH_X265" "WITH_AOM_DECODER" "WITH_AOM_ENCODER"] ++ ["-DWITH_LIBDE265=ON" "-DWITH_DAV1D=ON"];
  };
  libavif = c "libavif" {uses = [dav1d svt-av1 libwebp]; flags = ["-DAVIF_CODEC_DAV1D=SYSTEM" "-DAVIF_CODEC_SVT=SYSTEM" "-DAVIF_LIBYUV=OFF" "-DAVIF_LIBSHARPYUV=SYSTEM"];};
  libraw = p "libraw" {uses = [lcms2 libjpeg-turbo]; tools = auto; before = "autoreconf -fi"; flags = ["--disable-examples" "--disable-openmp"];};
  exiv2 = c "exiv2" {uses = [expat brotli]; flags = off ["EXIV2_ENABLE_INIH" "EXIV2_BUILD_EXIV2_COMMAND"];};
  qrencode = c "qrencode" {flags = off ["WITH_TOOLS"];};
  zxing-cpp = c "zxing-cpp" {flags = ["-DZXING_WRITERS=OLD" "-DZXING_EXAMPLES=OFF" "-DZXING_C_API=OFF"];};

  # ---- pages

  poppler-data = p "poppler-data" {build = "make install prefix=/usr DESTDIR=/build/out";};
  poppler = c "poppler" {
    uses = [freetype fontconfig harfbuzz cairo lcms2 libjpeg-turbo openjpeg libtiff libpng brotli poppler-data qtbase];
    flags = off ["ENABLE_QT5" "BUILD_QT6_TESTS" "ENABLE_GLIB" "ENABLE_BOOST" "ENABLE_NSS3" "ENABLE_GPGME" "ENABLE_LIBCURL" "BUILD_MANUAL_TESTS" "BUILD_CPP_TESTS"] ++ ["-DENABLE_QT6=ON" "-DENABLE_UNSTABLE_API_ABI_HEADERS=ON"];
  };
  djvulibre = p "djvulibre" {uses = [libjpeg-turbo]; tools = [pkgconf]; before = "cd djvulibre-*"; flags = ["--disable-desktopfiles" "--without-tiff"];};

  # ---- numbers

  gmp = p "gmp" {tools = [m4]; flags = ["--enable-cxx" "--enable-fat"]; environment.CFLAGS = "-O2 -std=gnu17";};
  mpfr = p "mpfr" {uses = [gmp];};
  libqalculate = p "libqalculate" {uses = [mpfr libxml2 icu]; tools = auto; before = "autoreconf -fi"; flags = ["--without-libcurl" "--without-gnuplot-call" "--disable-textport" "--disable-nls"];};

  # ---- film

  nasm = p "nasm" {};
  dav1d = lean "dav1d" {tools = [nasm]; flags = ["-Denable_tools=false" "-Denable_tests=false"];};
  x264 = p "x264" {tools = [nasm bash]; flags = ["--enable-shared" "--enable-pic" "--disable-cli"];};
  # one library that knows 8, 10 and 12 bits
  x265 = p "x265" {
    tools = [cmake ninja nasm pkgconf];
    build = ''
      of() { d=/build/$1; shift; cmake -G Ninja -S source -B $d -DCMAKE_INSTALL_PREFIX=/usr -DLIB_INSTALL_DIR=lib -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5 -DENABLE_CLI=OFF -DENABLE_LIBNUMA=OFF "$@"; ninja -C $d -j$NIX_BUILD_CORES; }
      deep="-DHIGH_BIT_DEPTH=ON -DEXPORT_C_API=OFF -DENABLE_SHARED=OFF"
      of 10 $deep
      of 12 $deep -DMAIN12=ON
      of 8 -DENABLE_SHARED=ON -DLINKED_10BIT=ON -DLINKED_12BIT=ON "-DEXTRA_LIB=/build/10/libx265.a;/build/12/libx265.a"
      DESTDIR=/build/out ninja -C /build/8 install
      rm -f /build/out/usr/lib/*.a
    '';
  };
  svt-av1 = c "svt-av1-hdr" {tools = [nasm]; flags = off ["BUILD_APPS"];};
  zimg = p "zimg" {tools = auto; before = "autoreconf -fi";};
  libass = p "libass" {uses = [freetype fribidi harfbuzz fontconfig]; tools = [nasm pkgconf]; flags = ["--disable-libunibreak"];};
  xxhash = p "xxhash" {how = "make"; flags = ["PREFIX=/usr" "LIBDIR=/usr/lib"]; after = "rm /build/out/usr/lib/*.a";};
  fast-float = c "fast-float" {};
  shaderc = c "shaderc" {
    uses = [glslang];
    tools = [python];
    # it installs glslang and SPIRV-Tools as well, which are packages of their own
    after = "cd /build/out/usr; mv lib all; mkdir lib; mv all/libshaderc_shared* lib/; mkdir lib/pkgconfig; mv all/pkgconfig/shaderc.pc lib/pkgconfig/; rm -r all; find bin include -mindepth 1 -maxdepth 1 ! -name glslc ! -name shaderc -exec rm -r {} +";
    flags = ["-DSHADERC_SKIP_TESTS=ON" "-DSHADERC_SKIP_EXAMPLES=ON" "-DSHADERC_SKIP_COPYRIGHT_CHECK=ON" "-DSPIRV_SKIP_TESTS=ON" "-DSPIRV_WERROR=OFF"
      "-DSHADERC_SPIRV_TOOLS_DIR=${source "spirv-tools"}" "-DSHADERC_SPIRV_HEADERS_DIR=${source "spirv-headers"}" "-DSHADERC_GLSLANG_DIR=${source "glslang"}"];
  };
  # what Dolby Vision says of each picture. cargo-c is what makes a C library of a crate
  libdovi = p "libdovi" {
    tools = [rust cargo-c];
    build = ''
      vendor() { mkdir -p /build/vendor; tar xzf $3 -C /build/vendor; echo "{\"files\":{},\"package\":\"$2\"}" >/build/vendor/$1/.cargo-checksum.json; }
      ${builtins.concatStringsSep "\n" (map (c: "vendor ${c}") (crates "${source "libdovi"}/Cargo.lock"))}
      mkdir .cargo; printf '[source.crates-io]\nreplace-with = "here"\n[source.here]\ndirectory = "/build/vendor"\n' >.cargo/config.toml
      cargo cinstall --release --frozen -j$NIX_BUILD_CORES --library-type cdylib --prefix /usr --libdir /usr/lib --destdir /build/out
    '';
  };
  libplacebo = lean "libplacebo" {
    uses = [lcms2 libdovi shaderc vulkan-loader];
    tools = [python jinja2 vulkan-headers fast-float xxhash];
    before = "sed -i 's/python_env.append/#/' meson.build";
    flags = ["-Ddemos=false" "-Dvulkan=enabled" "-Dvk-proc-addr=enabled" "-Dvulkan-registry=/usr/share/vulkan/registry/vk.xml" "-Dshaderc=enabled" "-Dlcms=enabled" "-Ddovi=enabled" "-Dlibdovi=enabled" "-Dxxhash=enabled"];
  };
  ffmpeg = p "ffmpeg" {
    uses = [dav1d lame libdrm libjxl libplacebo libva libvorbis libwebp libxml2 openssl opus soxr svt-av1 vulkan-loader x264 x265 zimg libass];
    tools = [nasm pkgconf perl shaderc spirv-headers vulkan-headers];
    build = ''
      ./configure --prefix=/usr --cc=clang --cxx=clang++ --ar=llvm-ar --nm=llvm-nm --ranlib=llvm-ranlib --strip=llvm-strip --enable-lto=thin \
        --disable-debug --disable-doc --disable-autodetect --disable-indevs --disable-outdevs --enable-indev=lavfi --disable-iconv \
        --enable-gpl --enable-version3 --enable-shared --disable-static --disable-ffplay \
        --enable-vulkan --glslc=/usr/bin/glslc --enable-libplacebo --enable-libdav1d --enable-libopus --enable-libsvtav1 --enable-libx264 --enable-libx265 --enable-zlib \
        --enable-openssl --enable-libmp3lame --enable-libvorbis --enable-libjxl --enable-libwebp --enable-libxml2 --enable-libsoxr --enable-libzimg --enable-libass --enable-vaapi --enable-libdrm
      grep -q 'define CONFIG_AVGBLUR_VULKAN_FILTER 1' config_components.h # else glslc did not work
      make -j$NIX_BUILD_CORES
      make install DESTDIR=/build/out
    '';
  };
}
