# Mesa, and Qt on top of it
{
  p, # NAME, and what is special about it: a package
  ...
}: self:
with self; let
  # a part of Qt: all of them come alike
  part = name: more:
    p name (more
      // {
        how = "cmake";
        uses = [qtbase] ++ (more.uses or []);
        tools = [python perl vulkan-headers] ++ (more.tools or []);
        flags = ["-DQT_BUILD_EXAMPLES=OFF" "-DQT_BUILD_TESTS=OFF" "-DQT_GENERATE_SBOM=OFF"] ++ (more.flags or []);
      });
in {
  libva = p "libva" {
    how = "meson";
    uses = [libdrm libx11 libxext libxfixes libxcb wayland];
    flags = ["-Dwith_x11=yes" "-Dwith_wayland=yes" "-Dwith_glx=no" "-Dwith_win32=no" "-Ddriverdir=/usr/lib/dri"];
    after = "rm -rf /build/out/etc";
  };
  # what orion's card takes, and softpipe for where there is none
  mesa = p "mesa" {
    tuned = true;
    how = "meson";
    before = "patch -p1 <${../patches/mesa-zink.patch}"; # drop once mesa or stel carries it
    uses = [libdrm libglvnd expat zstd elfutils wayland libx11 libxcb libxext libxfixes libxshmfence libxxf86vm libxrandr xcb-util-keysyms libdisplay-info lm_sensors vulkan-loader systemd];
    tools = [mako pyyaml packaging python bison flex glslang spirv-tools libva wayland-protocols xorgproto];
    flags = [
      "-Dauto_features=disabled" "-Db_ndebug=true" "-Dplatforms=x11,wayland" "-Dgallium-drivers=radeonsi,zink,softpipe" "-Dvulkan-drivers=amd" "-Dvulkan-layers=device-select" "-Dllvm=disabled"
      "-Damd-use-llvm=false" "-Dgallium-extra-hud=true" "-Dlmsensors=enabled" "-Dallow-kcmp=enabled" "-Ddisplay-info=enabled" "-Dopengl=true" "-Dglx=dri" "-Degl=enabled" "-Dgbm=enabled" "-Dgles1=enabled" "-Dgles2=enabled" "-Dglvnd=enabled"
      "-Dshader-cache=enabled" "-Dxlib-lease=enabled" "-Dxmlconfig=enabled" "-Dexpat=enabled" "-Dzlib=enabled" "-Dzstd=enabled" "-Dvideo-codecs=all" "-Dgallium-va=enabled" "-Dbuild-tests=false"
    ];
  };

  md4c = p "md4c" {how = "cmake"; flags = ["-DBUILD_SHARED_LIBS=ON"];};

  qtbase = p "qtbase" {
    how = "cmake";
    uses = [
      mesa libglvnd vulkan-loader glib dbus openssl icu pcre2 double-conversion zstd fontconfig freetype harfbuzz libpng libjpeg-turbo sqlite md4c systemd libinput mtdev libxkbcommon wayland
      libx11 libxcb libxext libxi libxrender xcb-util xcb-util-image xcb-util-keysyms xcb-util-renderutil xcb-util-wm xcb-util-cursor
    ];
    tools = [python perl vulkan-headers xorgproto];
    flags = [
      "-DINSTALL_ARCHDATADIR=lib/qt6" "-DINSTALL_DATADIR=share/qt6" "-DINSTALL_INCLUDEDIR=include/qt6" "-DINSTALL_MKSPECSDIR=lib/qt6/mkspecs" "-DINSTALL_LIBEXECDIR=lib/qt6/libexec" "-DINSTALL_SYSCONFDIR=/etc/xdg"
      "-DQT_BUILD_EXAMPLES=OFF" "-DQT_BUILD_TESTS=OFF" "-DQT_GENERATE_SBOM=OFF" "-DQT_FEATURE_journald=ON" "-DQT_FEATURE_openssl_linked=ON" "-DQT_FEATURE_vulkan=ON" "-DQT_FEATURE_egl=ON" "-DQT_FEATURE_glib=ON"
      "-DQT_FEATURE_system_harfbuzz=ON" "-DQT_FEATURE_system_freetype=ON" "-DQT_FEATURE_system_png=ON" "-DQT_FEATURE_system_jpeg=ON" "-DQT_FEATURE_system_pcre2=ON" "-DQT_FEATURE_system_doubleconversion=ON" "-DQT_FEATURE_system_sqlite=ON" "-DQT_FEATURE_system_xcb_xinput=OFF"
      "-DQT_FEATURE_cups=OFF" "-DQT_FEATURE_gtk3=OFF" "-DQT_FEATURE_sql_mysql=OFF" "-DQT_FEATURE_sql_psql=OFF" "-DQT_FEATURE_sql_odbc=OFF" "-DQT_FEATURE_no_direct_extern_access=OFF"
    ];
  };
  qtshadertools = part "qtshadertools" {};
  qtlanguageserver = part "qtlanguageserver" {};
  qtsvg = part "qtsvg" {};
  qtdeclarative = part "qtdeclarative" {uses = [qtshadertools qtsvg qtlanguageserver];};
  qtwayland = part "qtwayland" {uses = [qtdeclarative wayland libxkbcommon]; tools = [wayland-protocols];};
  qtimageformats = part "qtimageformats" {uses = [libtiff libwebp]; flags = ["-DQT_FEATURE_jasper=OFF" "-DQT_FEATURE_mng=OFF"];};
  qttools = part "qttools" {uses = [qtdeclarative zstd]; flags = ["-DQT_FEATURE_assistant=OFF" "-DQT_FEATURE_clang=OFF" "-DQT_FEATURE_qdoc=OFF"];};
  qt5compat = part "qt5compat" {uses = [icu qtdeclarative];};
  qtpositioning = part "qtpositioning" {uses = [qtdeclarative];};
  qtlocation = part "qtlocation" {uses = [qtpositioning];};
  qtquicktimeline = part "qtquicktimeline" {uses = [qtdeclarative];};
  qtquick3d = part "qtquick3d" {uses = [qtquicktimeline];};
  qtgraphs = part "qtgraphs" {uses = [qtquick3d];};
  qtsensors = part "qtsensors" {uses = [qtdeclarative];};
  qtspeech = part "qtspeech" {uses = [qtdeclarative qtmultimedia];};
  qtwebsockets = part "qtwebsockets" {uses = [qtdeclarative];};
  qtmultimedia = part "qtmultimedia" {uses = [qtdeclarative qtsvg libva libpulse libxext libxrandr pipewire ffmpeg]; flags = ["-DQT_FEATURE_gstreamer=OFF"];};
}
