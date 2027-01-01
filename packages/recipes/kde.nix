# KDE's Frameworks and Plasma. They come alike, so what each needs of the others is a list,
# ../kde.json, from KDE's own metadata less what nobody here wants. What else a few need is here
{
  p, # NAME, and what is special about it: a package
  source,
  sources,
  vendored,
  ...
}: self:
with self; let
  needs = builtins.fromJSON (builtins.readFile ../kde.json);
  # and what some need besides
  others = {
    union = {uses = [cxx-rust-cssparser]; flags = ["-DBUILD_TOOLS=OFF"];};
    dolphin = {uses = [qtmultimedia];};
    kdeplasma-addons = {uses = [qt5compat qtmultimedia icu systemd]; before = "sed -i '/^add_subdirectory(kdeds)/d; /^find_package(Corrosion/d' CMakeLists.txt";}; # no helper of root's for the lights of a keyboard
    kactivitymanagerd = {tools = [boost];};
    libplasma = {uses = [qt5compat]; tools = [wayland-protocols];};
    ktexteditor = {uses = [qtspeech];};
    ark = {uses = [libarchive libzip]; };
    baloo = {uses = [lmdb];};
    breeze = {flags = ["-DBUILD_QT5=OFF" "-DBUILD_QT6=ON"];};
    breeze-gtk = {tools = [sassc pycairo];};
    breeze-icons = {tools = [lxml];};
    ffmpegthumbs = {uses = [ffmpeg taglib];};
    gwenview = {uses = [kcolorpicker kimageannotator qtmultimedia exiv2 lcms2 libpng libtiff libjpeg-turbo];};
    karchive = {uses = [bzip2 xz zstd openssl];};
    kauth = {uses = [polkit-qt-1];};
    kde-gtk-config = {uses = [gtk3 gsettings-desktop-schemas]; tools = [sassc];};
    kdegraphics-thumbnailers = {flags = ["-DDISABLE_MOBIPOCKET=ON"];};
    kfilemetadata = {uses = [attr taglib exiv2 ffmpeg];};
    kglobalacceld = {uses = [xcb-util-keysyms];};
    kguiaddons = {uses = [wayland libx11 libxcb]; tools = [wayland-protocols plasma-wayland-protocols];};
    kholidays = {tools = [flex bison];};
    kidletime = {uses = [wayland libxkbcommon libxext libx11 libxcb]; tools = [wayland-protocols plasma-wayland-protocols];};
    kimageformats = {uses = [libavif libheif libjxl libraw openjpeg]; flags = ["-DKIMAGEFORMATS_HEIF=ON" "-DKIMAGEFORMATS_JXL=ON"];};
    kinfocenter = {uses = [libdrm libglvnd qtgraphs systemd];};
    kio = {uses = [acl util-linux libxslt libxml2];};
    kio-extras = {uses = [libproxy taglib exiv2 libxcursor]; flags = ["-DBUILD_ACTIVITIES=ON"];};
    kirigami-addons = {tools = [rust];};
    knotifications = {uses = [libcanberra];};
    knighttime = {uses = [qtpositioning];};
    knotifyconfig = {uses = [libcanberra];};
    kpipewire = {uses = [pipewire ffmpeg libva libdrm libepoxy mesa wayland];};
    kquickimageeditor = {uses = [opencv highway];};
    kscreen = {uses = [qt5compat qtsensors libxcb libxi]; tools = [wayland-protocols];};
    kscreenlocker = {uses = [pam wayland libxcb xcb-util-keysyms libxi]; tools = [wayland-protocols];};
    ksystemstats = {before = "sed -i '/find_package(KF6NetworkManagerQt/d' CMakeLists.txt"; uses = [lm_sensors systemd libnl];};
    ktextwidgets = {flags = ["-DWITH_TEXT_TO_SPEECH=OFF"];};
    kwallet = {flags = ["-DBUILD_KWALLETD=OFF" "-DBUILD_KSECRETD=OFF" "-DBUILD_KWALLET_QUERY=OFF"];};
    kwayland = {uses = [wayland]; tools = [wayland-protocols];};
    kwi = {uses = [libghostty-vt];};
    kwin = {
      before = "patch -p1 <${../patches/kwin-modeset.patch}"; # invent.kde.org/plasma/kwin/-/merge_requests/10659; drop once kwin is 6.8.5
      uses = [qt5compat qtsensors libepoxy mesa libinput libdisplay-info libei lcms2 pipewire wayland libcanberra systemd libxcvt xwayland xcb-util-cursor xcb-util-keysyms xcb-util-wm libdrm libxkbcommon vulkan-loader];
      tools = [wayland-protocols hwdata];
    };
    kwindowsystem = {uses = [wayland libx11 libxfixes xcb-util-keysyms xcb-util-wm]; tools = [wayland-protocols plasma-wayland-protocols];};
    layer-shell-qt = {uses = [wayland libxkbcommon]; tools = [wayland-protocols];};
    libkdcraw = {uses = [libraw];};
    libkscreen = {uses = [wayland libxcb]; tools = [wayland-protocols plasma-wayland-protocols];};
    libksysguard = {uses = [libnl libcap libpcap lm_sensors]; };
    okular = {uses = [discount ebook-tools poppler djvulibre libjpeg-turbo libtiff]; flags = ["-DFORCE_NOT_REQUIRED_DEPENDENCIES=KF6DocTools;KF6Purpose;QMobipocket6;CHM;LibZip;LibSpectre;KExiv2Qt6;Phonon4Qt6;Qt6TextToSpeech"];};
    plasma-desktop = {uses = [libwacom qt5compat libinput libxkbfile libxcursor xkeyboard-config xcb-util-keysyms xcb-util-image libcanberra libevdev systemd]; tools = [wayland-protocols]; flags = ["-DBUILD_KCM_MOUSE_X11=OFF" "-DBUILD_KCM_TOUCHPAD_X11=OFF"];};
    plasma-integration = {uses = [qt5compat libxcursor wayland]; tools = [wayland-protocols]; flags = ["-DBUILD_QT5=OFF"];};
    plasma-pa = {uses = [libpulse pulseaudio-qt libcanberra];};
    plasma-workspace = {uses = [libice libsm libxtst libxi qtlocation accountsservice libxcrypt fontconfig qt5compat qtpositioning libqalculate pipewire libxcursor libxft icu systemd libcanberra xcb-util-image xcb-util]; tools = [wayland-protocols]; flags = ["-DBUILD_GEOTIMEZONED=OFF"];};
    powerdevil = {uses = [qcoro systemd libcap libxcb];};
    prison = {uses = [libdmtx qrencode zxing-cpp qtmultimedia];};
    pulseaudio-qt = {uses = [libpulse];};
    solid = {uses = [systemd util-linux]; tools = [flex bison];};
    sonnet = {uses = [aspell];};
    spectacle = {uses = [pipewire tesseract opencv zxing-cpp wayland libxcb xcb-util-image xcb-util-cursor xcb-util]; tools = [wayland-protocols];};
    # Qt is made without CUPS, so there is nothing to print with
    xdg-desktop-portal-kde = {
      uses = [pipewire wayland];
      tools = [wayland-protocols];
      before = ''
        sed -i '/^ *print\.\(cpp\|h\)$/d' src/CMakeLists.txt
        sed -i '/m_print\|class PrintPortal\|"print\.h"/d' src/desktopportal.cpp src/desktopportal.h
        sed -i 's/org\.freedesktop\.impl\.portal\.Print;//' data/kde.portal
      '';
    };
  };
  of = name: more:
    p name (more
      // {
        how = "cmake";
        uses = [qtbase qtdeclarative qtsvg] ++ map (n: self.${n}) needs.${name} ++ (more.uses or []);
        tools = [extra-cmake-modules qttools vulkan-headers gettext python perl tar] ++ # its templates are packed in order only by GNU's tar
          (more.tools or []);
        flags = ["-DCMAKE_PROJECT_INCLUDE=${../headers}/once.cmake" "-DBUILD_TESTING=OFF" "-DBUILD_QCH=OFF" "-DBUILD_DOC=OFF" "-DBUILD_PYTHON_BINDINGS=OFF" "-DQT_MAJOR_VERSION=6" "-DKDE_INSTALL_USE_QT_SYS_PATHS=ON" "-DKDE_INSTALL_SYSCONFDIR=/usr/share/kde-etc"] ++ (more.flags or []);
      });
in
  builtins.mapAttrs (name: _: of name (others.${name} or {})) needs
  // {
    extra-cmake-modules = p "extra-cmake-modules" {how = "cmake"; flags = ["-DBUILD_TESTING=OFF" "-DBUILD_HTML_DOCS=OFF" "-DBUILD_MAN_DOCS=OFF" "-DBUILD_QTHELP_DOCS=OFF"];};
    polkit-qt-1 = p "polkit-qt-1" {how = "cmake"; uses = [qtbase polkit]; tools = [extra-cmake-modules]; flags = ["-DBUILD_TEST=OFF" "-DBUILD_EXAMPLES=OFF" "-DQT_MAJOR_VERSION=6"];};
    qcoro = p "qcoro" {how = "cmake"; uses = [qtbase qtdeclarative qtwebsockets]; flags = ["-DBUILD_SHARED_LIBS=ON" "-DQCORO_BUILD_EXAMPLES=OFF" "-DQCORO_BUILD_TESTING=OFF" "-DQCORO_WITH_QTWEBSOCKETS=OFF"];};

    # ---- what they need that nobody else does

    cython = p "cython" {uses = [python]; build = "to=/build/out/usr/lib/python3.14/site-packages; mkdir -p $to; cp -r Cython pyximport cython.py $to";};
    setuptools = p "setuptools" {uses = [python]; build = "to=/build/out/usr/lib/python3.14/site-packages; mkdir -p $to; cp -r setuptools _distutils_hack $to; echo 'import _distutils_hack; _distutils_hack.do_override()' >$to/distutils-precedence.pth";};
    lxml = p "lxml" {
      uses = [python libxml2 libxslt];
      tools = [cython setuptools pkgconf];
      build = "python3 setup.py build_ext --inplace --with-cython -j$NIX_BUILD_CORES; to=/build/out/usr/lib/python3.14/site-packages; mkdir -p $to; cp -r src/lxml $to; find $to -name '*.c' -delete";
    };
    pycairo = p "pycairo" {how = "meson"; uses = [python cairo]; flags = ["-Dtests=false" "-Dpython.install_env=system"];};
    libxslt = p "libxslt" {uses = [libxml2]; tools = [pkgconf]; flags = ["--without-python" "--without-crypto"];};
    libdmtx = p "libdmtx" {how = "cmake"; flags = ["-DBUILD_SHARED_LIBS=ON" "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"];};
    corrosion = p "corrosion" {how = "cmake"; tools = [rust]; flags = ["-DCORROSION_BUILD_TESTS=OFF"];};
    cxx-rust-cssparser = p "cxx-rust-cssparser" {
      how = "cmake";
      tools = [corrosion rust extra-cmake-modules];
      before = vendored {lock = "${source "cxx-rust-cssparser"}/rust/Cargo.lock";};
      flags = ["-DBUILD_DOCS=OFF" "-DBUILD_TESTING=OFF" "-DBUILD_EXAMPLES=OFF"];
    };
    libice = p "libice" {uses = [xorgproto]; tools = [pkgconf util-macros xtrans]; flags = ["--disable-docs" "--disable-specs"];};
    libsm = p "libsm" {uses = [libice util-linux]; tools = [pkgconf util-macros xtrans]; flags = ["--disable-docs"];};
    libwacom = p "libwacom" {how = "meson"; uses = [glib libgudev libevdev]; tools = [python]; flags = ["-Dtests=disabled" "-Ddocumentation=disabled"];};
    libproxy = p "libproxy" {how = "meson"; uses = [curl duktape glib]; tools = [gsettings-desktop-schemas]; flags = ["-Dauto_features=disabled" "-Drelease=true" "-Dtests=false" "-Ddocs=false" "-Dvapi=false" "-Dintrospection=false" "-Dconfig-gnome=false" "-Dconfig-env=true" "-Dconfig-kde=true" "-Dpacrunner-duktape=true" "-Dcurl=true"];};
    kcolorpicker = p "kcolorpicker" {how = "cmake"; uses = [qtbase]; tools = [vulkan-headers]; flags = ["-DBUILD_WITH_QT6=ON" "-DBUILD_SHARED_LIBS=ON" "-DBUILD_EXAMPLE=OFF"];};
    kimageannotator = p "kimageannotator" {how = "cmake"; uses = [kcolorpicker qtsvg]; tools = [qttools vulkan-headers]; flags = ["-DBUILD_WITH_QT6=ON" "-DBUILD_SHARED_LIBS=ON" "-DBUILD_EXAMPLE=OFF"];};
    # what reads the text in a screenshot, if it is English
    leptonica = p "leptonica" {how = "cmake"; uses = [giflib libjpeg-turbo libpng libtiff libwebp openjpeg]; flags = ["-DBUILD_SHARED_LIBS=ON" "-DSW_BUILD=OFF"];};
    tesseract = p "tesseract" {
      how = "cmake";
      uses = [leptonica];
      flags = ["-DTESSDATA_PREFIX=/usr/share" "-DBUILD_SHARED_LIBS=ON" "-DBUILD_TRAINING_TOOLS=OFF" "-DBUILD_TESTS=OFF" "-DDISABLE_ARCHIVE=ON" "-DDISABLE_CURL=ON" "-DENABLE_NATIVE=OFF" "-DSW_BUILD=OFF"];
      after = "mkdir -p /build/out/usr/share/tessdata; cp ${source "tessdata"}/eng.traineddata ${source "tessdata"}/osd.traineddata /build/out/usr/share/tessdata/";
    };
    discount = p "discount" {
      tools = [pkgconf];
      build = ''
        ./configure.sh --prefix=/usr --libdir=/usr/lib --mandir=/usr/share/man --shared --pkg-config
        make -j1
        make install DESTDIR=/build/out
      '';
    };
    ebook-tools = p "ebook-tools" {how = "cmake"; uses = [libxml2 libzip]; tools = [pkgconf]; flags = ["-DCMAKE_POLICY_VERSION_MINIMUM=3.5"];};
    libzip = p "libzip" {how = "cmake"; uses = [bzip2 xz zstd openssl]; flags = ["-DBUILD_REGRESS=OFF" "-DBUILD_EXAMPLES=OFF" "-DBUILD_DOC=OFF" "-DBUILD_OSSFUZZ=OFF" "-DENABLE_GNUTLS=OFF" "-DENABLE_MBEDTLS=OFF"];};
    libxft = p "libxft" {uses = [fontconfig freetype libxrender libx11]; tools = [pkgconf util-macros xorgproto];};
    libsass = p "libsass" {tools = [autoconf automake libtool perl]; before = "echo ${sources.libsass.version} >VERSION; autoreconf -fi";};
    sassc = p "sassc" {uses = [libsass]; tools = [autoconf automake libtool perl]; before = "echo ${sources.sassc.version} >VERSION; autoreconf -fi"; flags = ["--with-libsass=/usr"];};
    # for blurring and cutting out, so two of its parts
    opencv = p "opencv" {
      how = "cmake";
      tools = [python];
      flags = ["-DBUILD_LIST=core,imgproc" "-DBUILD_TESTS=OFF" "-DBUILD_PERF_TESTS=OFF" "-DBUILD_EXAMPLES=OFF" "-DBUILD_opencv_apps=OFF" "-DBUILD_JAVA=OFF" "-DWITH_IPP=OFF" "-DWITH_ITT=OFF" "-DWITH_OPENCL=OFF" "-DWITH_ADE=OFF" "-DWITH_FFMPEG=OFF" "-DWITH_GTK=OFF" "-DWITH_PROTOBUF=OFF" "-DWITH_LAPACK=OFF" "-DOPENCV_GENERATE_PKGCONFIG=ON"];
    };
  }
