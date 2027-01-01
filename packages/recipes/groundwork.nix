# What a desktop stands on: windows, letters, pictures, and the devices behind them
{
  p, # NAME, and what is special about it: a package
  lean,
  pure,
  auto,
  source,
  ...
}: self:
with self; let
  # one of the X11 libraries: they come alike
  x = name: uses: p name {uses = [xorgproto] ++ uses; tools = [pkgconf util-macros]; flags = ["--disable-specs" "--without-xmlto" "--without-fop" "--enable-malloc0returnsnull=no"];};
  xcb = name: uses: p name {uses = [libxcb] ++ uses; tools = [pkgconf m4 util-macros];};
in {
  # ---- letters and numbers

  pcre2 = p "pcre2" {flags = ["--enable-unicode" "--enable-jit" "--enable-pcre2-16" "--enable-pcre2-32"];};
  glib = lean "glib" {
    uses = [pcre2 libffi util-linux];
    tools = [packaging gettext];
    flags = ["-Dtests=false" "-Dintrospection=disabled" "-Dlibmount=enabled"];
  };
  libxml2 = p "libxml2" {how = "meson"; uses = [icu]; before = "sed -i \"s/'git', 'describe'/'false'/\" meson.build"; flags = ["-Dicu=enabled" "-Dpython=disabled" "-Dreadline=disabled" "-Dhistory=disabled"];};
  icu = p "icu" {
    tools = [python];
    before = "cd source 2>/dev/null || cd icu4c/source";
    flags = ["--disable-samples" "--disable-tests" "--disable-static"];
  };
  double-conversion = p "double-conversion" {how = "cmake"; flags = ["-DBUILD_SHARED_LIBS=ON" "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"];};
  sqlite = p "sqlite" {uses = [readline]; flags = ["--soname=legacy" "--all"]; c = "-DSQLITE_ENABLE_COLUMN_METADATA";};
  gettext = p "gettext" {uses = [glibc-extra]; flags = ["-C" "--disable-java" "--disable-csharp" "--disable-nls" "--without-emacs" "--with-included-gettext" "--with-included-libxml"]; c = "-std=gnu17";};
  packaging = pure "packaging" "src/packaging" {};
  mako = pure "mako" "mako" {uses = [markupsafe];};
  pyyaml = pure "pyyaml" "lib/yaml" {};
  acl = p "acl" {uses = [attr]; flags = ["--disable-nls"]; after = "rm -rf /build/out/etc";};
  attr = p "attr" {flags = ["--disable-nls"]; after = "rm -rf /build/out/etc";};
  tzdata = p "tzdata" {build = "make install DESTDIR=/build/out CC=clang TOPDIR=/usr USRDIR= ZFLAGS='-b fat' REDO=posix_only; rm -rf /build/out/etc /build/out/usr/lib /build/out/usr/bin /build/out/usr/share/man; true";};
  iana-etc = p "iana-etc" {build = "mkdir -p /build/out/usr/share/iana; cp services protocols /build/out/usr/share/iana/ 2>/dev/null || cp etc/* /build/out/usr/share/iana/";};

  # ---- pictures

  libpng = p "libpng" {};
  libjpeg-turbo = p "libjpeg-turbo" {how = "cmake"; tools = [nasm]; flags = ["-DENABLE_STATIC=OFF" "-DREQUIRE_SIMD=ON" "-DWITH_TOOLS=ON"];};
  lcms2 = p "lcms2" {};
  freetype = lean "freetype" {uses = [libpng]; flags = ["-Dpng=enabled" "-Dzlib=system"];};
  fontconfig = lean "fontconfig" {uses = [freetype expat]; tools = [gperf]; flags = ["-Ddoc=disabled" "-Dtests=disabled" "-Dcache-build=disabled" "-Dxml-backend=expat"]; after = "mkdir -p /build/out/usr/share/fontconfig; mv /build/out/etc/fonts /build/out/usr/share/fontconfig/etc; rmdir /build/out/etc; rm -rf /build/out/var";};
  # its programs are apart, as all that draws letters waits for the library
  fontconfig-tools = lean "fontconfig" {name = "fontconfig-tools"; uses = [fontconfig]; tools = [gperf]; flags = ["-Ddoc=disabled" "-Dtests=disabled" "-Dtools=enabled" "-Dcache-build=disabled" "-Dxml-backend=expat"]; after = "cd /build/out; rm -r etc usr/share usr/include usr/lib var; cd /build/work";};
  harfbuzz = lean "harfbuzz" {uses = [freetype glib icu]; flags = ["-Dfreetype=enabled" "-Dglib=enabled" "-Dicu=enabled" "-Dtests=disabled" "-Ddocs=disabled"];};
  fribidi = lean "fribidi" {flags = ["-Ddocs=false" "-Dtests=false"];};
  pixman = lean "pixman" {flags = ["-Dtests=disabled"];};
  cairo = lean "cairo" {uses = [pixman fontconfig glib libx11 libxext libxrender libxcb]; flags = ["-Dfontconfig=enabled" "-Dfreetype=enabled" "-Dglib=enabled" "-Dpng=enabled" "-Dxcb=enabled" "-Dxlib=enabled" "-Dtests=disabled" "-Dzlib=enabled"];};
  pango = lean "pango" {uses = [cairo harfbuzz fribidi]; flags = ["-Dbuild-testsuite=false" "-Dbuild-examples=false" "-Dintrospection=disabled" "-Dfontconfig=enabled" "-Dfreetype=enabled" "-Dcairo=enabled"];};

  # ---- devices

  hwdata = p "hwdata" {tools = [coreutils]; build = "./configure --prefix=/usr --datadir=/usr/share; make install DESTDIR=/build/out";};
  libdrm = lean "libdrm" {flags = ["-Damdgpu=enabled" "-Dudev=true" "-Dtests=false"]; uses = [systemd];};
  libevdev = lean "libevdev" {flags = ["-Dtests=disabled" "-Ddocumentation=disabled"];};
  mtdev = p "mtdev" {};
  libinput = lean "libinput" {uses = [libevdev mtdev systemd]; flags = ["-Dlibwacom=false" "-Ddebug-gui=false" "-Dtests=false" "-Dzshcompletiondir=no"];};
  libgudev = lean "libgudev" {before = "sed -i \"s/-export-dynamic/-Wl,--export-dynamic/\" gudev/meson.build"; uses = [glib systemd]; tools = [packaging]; flags = ["-Dtests=disabled" "-Dintrospection=disabled" "-Dvapi=disabled"];};
  libdisplay-info = lean "libdisplay-info" {tools = [hwdata python];};
  libei = lean "libei" {uses = [libxkbcommon systemd]; tools = [python jinja2]; flags = ["-Dtests=disabled" "-Dliboeffis=enabled"];};
  lm_sensors = p "lm_sensors" {how = "make"; tools = [bison flex perl]; flags = ["PREFIX=/usr" "ETCDIR=/etc" "CC=clang" "LIBDIR=/usr/lib" "SBINDIR=/usr/bin" "PROG_EXTRA="]; after = "rm -rf /build/out/etc";};
  alsa-lib = p "alsa-lib" {};
  procps = p "procps" {uses = [ncurses systemd]; tools = [pkgconf autoconf automake libtool gettext m4 perl]; before = "echo ${"4"} >/dev/null; [ -e configure ] || ./autogen.sh"; flags = ["--disable-nls" "--with-systemd" "--disable-kill"];};
  kbd = p "kbd" {uses = [pam]; tools = [coreutils pkgconf flex bison]; flags = ["--disable-nls" "--disable-tests"]; after = "rm -rf /build/out/etc";};

  # ---- windows

  xkeyboard-config = lean "xkeyboard-config" {tools = [python perl]; flags = ["-Dnls=false"];};
  wayland = lean "wayland" {uses = [libffi expat libxml2]; flags = ["-Dtests=false" "-Ddocumentation=false" "-Ddtd_validation=false"];};
  wayland-protocols = lean "wayland-protocols" {tools = [wayland]; flags = ["-Dtests=false"];};
  libxkbcommon = lean "libxkbcommon" {uses = [xkeyboard-config libxcb libxml2]; tools = [bison wayland wayland-protocols]; flags = ["-Denable-docs=false" "-Denable-x11=true" "-Denable-wayland=false" "-Dxkb-config-root=/usr/share/xkeyboard-config-2"];};
  dbus = lean "dbus" {uses = [expat systemd]; flags = ["-Dmessage_bus=false" "-Dtools=true" "-Dsystemd=enabled" "-Dmodular_tests=disabled" "-Dxml_docs=disabled" "-Ddoxygen_docs=disabled" "-Dqt_help=disabled"]; after = "rm -rf /build/out/etc /build/out/var";};

  util-macros = p "util-macros" {tools = auto; before = "autoreconf -fi";};
  xorgproto = lean "xorgproto" {flags = ["-Dlegacy=true"]; after = "rm /build/out/usr/include/X11/extensions/XKBgeom.h";}; # libx11 has that
  xcb-proto = p "xcb-proto" {tools = [python];};
  xtrans = p "xtrans" {tools = [pkgconf util-macros];};
  libxau = x "libxau" [];
  libxdmcp = x "libxdmcp" [];
  libxcb = p "libxcb" {uses = [libxau libxdmcp]; tools = [pkgconf python xcb-proto xorgproto util-macros]; flags = ["--without-doxygen"];};
  libx11 = p "libx11" {uses = [libxcb xorgproto]; tools = [pkgconf xtrans util-macros]; flags = ["--disable-specs" "--without-xmlto" "--without-fop"];};
  libxext = x "libxext" [libx11];
  libxfixes = x "libxfixes" [libx11];
  libxi = x "libxi" [libxext libxfixes];
  libxrender = x "libxrender" [libx11];
  libxrandr = x "libxrandr" [libxext libxrender];
  libxcursor = x "libxcursor" [libxrender libxfixes];
  libxcomposite = x "libxcomposite" [libxfixes];
  libxdamage = x "libxdamage" [libxfixes];
  libxtst = x "libxtst" [libxi];
  libxinerama = x "libxinerama" [libxext];
  libxshmfence = x "libxshmfence" [];
  libxxf86vm = x "libxxf86vm" [libxext];
  libxkbfile = lean "libxkbfile" {uses = [libx11];};
  xcb-util = xcb "xcb-util" [];
  xcb-util-image = xcb "xcb-util-image" [xcb-util];
  xcb-util-keysyms = xcb "xcb-util-keysyms" [xorgproto];
  xcb-util-renderutil = xcb "xcb-util-renderutil" [];
  xcb-util-wm = xcb "xcb-util-wm" [];
  xcb-util-cursor = xcb "xcb-util-cursor" [xcb-util-image xcb-util-renderutil];

  libglvnd = lean "libglvnd" {uses = [libx11 libxext]; flags = ["-Dx11=enabled" "-Dglx=enabled"];};
  libepoxy = lean "libepoxy" {uses = [libglvnd libx11]; flags = ["-Dtests=false" "-Dx11=true" "-Dglx=yes" "-Degl=yes"];};
  vulkan-headers = p "vulkan-headers" {how = "cmake"; tools = [python];};
  vulkan-loader = p "vulkan-loader" {how = "cmake"; uses = [wayland libxcb libx11 libxrandr]; tools = [vulkan-headers python]; flags = ["-DBUILD_TESTS=OFF" "-DCMAKE_INSTALL_INCLUDEDIR=include" "-DSYSCONFDIR=/etc"];};
  spirv-headers = p "spirv-headers" {how = "cmake"; tools = [python];};
  spirv-tools = p "spirv-tools" {how = "cmake"; tools = [python]; flags = ["-DSPIRV-Headers_SOURCE_DIR=${source "spirv-headers"}" "-DBUILD_SHARED_LIBS=ON" "-DSPIRV_SKIP_TESTS=ON" "-DSPIRV_WERROR=OFF"];};
  glslang = p "glslang" {how = "cmake"; uses = [spirv-tools]; tools = [python spirv-headers]; flags = ["-DBUILD_SHARED_LIBS=ON" "-DALLOW_EXTERNAL_SPIRV_TOOLS=ON" "-DGLSLANG_TESTS=OFF"];};
}
