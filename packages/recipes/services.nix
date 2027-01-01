# What a desktop has running beside it, and GTK for the programs that want it
{
  p, # NAME, and what is special about it: a package
  lean,
  auto,
  source,
  sources,
  ...
}: self:
with self; {
  # ---- who may do what

  duktape = p "duktape" {how = "make"; before = "mv Makefile.sharedlibrary Makefile"; flags = ["INSTALL_PREFIX=/usr"]; after = "rm /build/out/usr/lib/libduktaped.*";};
  polkit = lean "polkit" {
    uses = [glib expat pam systemd duktape];
    tools = [gettext perl];
    flags = ["-Dintrospection=false" "-Dpam_prefix=/usr/lib/pam.d"];
    # the helper comes through its socket, so nothing here is setuid
    after = ''
      rm /build/out/usr/bin/pkexec /build/out/usr/bin/pkttyagent # writ has the one that asks
      printf '%s\n' 'auth required pam_unix.so' 'account required pam_unix.so' 'password required pam_deny.so' 'session required pam_unix.so' >/build/out/usr/lib/pam.d/polkit-1
    '';
  };
  # busybox's xxd ends with a comma already
  rtkit = lean "rtkit" {before = "sed -i 's/^,0x00};/0x00};/' rtkit-daemon.c"; uses = [dbus libcap polkit systemd]; flags = ["-Dlibsystemd=enabled" "-Dinstalled_tests=false"];};
  accountsservice = lean "accountsservice" {
    before = "printf '#!/bin/sh\necho ${sources.accountsservice.version}\n' >generate-version.sh"; # it asks git
    uses = [glib polkit json-c dbus libxcrypt systemd];
    tools = [gettext];
    flags = ["-Dintrospection=false" "-Dvapi=false" "-Dtests=false"];
  };
  upower = lean "upower" {
    uses = [glib libgudev polkit systemd];
    tools = [gettext];
    # its settings are not for /etc
    flags = ["--sysconfdir=/usr/share" "-Dos_backend=linux" "-Dpolkit=enabled" "-Dman=false" "-Dgtk-doc=false" "-Dinstalled_tests=false"];
  };

  # ---- what programs ask the desktop for

  dconf = lean "dconf" {uses = [glib dbus systemd]; flags = ["-Dbash_completion=false" "-Dman=false" "-Dvapi=false"];};
  gsettings-desktop-schemas = lean "gsettings-desktop-schemas" {uses = [glib]; tools = [gettext]; flags = ["-Dintrospection=false"];};
  json-glib = lean "json-glib" {uses = [glib]; tools = [gettext]; flags = ["-Dtests=false" "-Dconformance=false" "-Dinstalled_tests=false"];};
  fuse3 = lean "fuse3" {
    uses = [util-linux];
    flags = ["-Dexamples=false" "-Dtests=false" "-Duseroot=false" "-Dinitscriptdir=" "-Dudevrulesdir=/usr/lib/udev/rules.d"];
    after = "rm -r /build/out/etc";
  };
  bubblewrap = lean "bubblewrap" {uses = [libcap]; flags = ["-Dtests=false"];};
  xdg-dbus-proxy = lean "xdg-dbus-proxy" {uses = [glib]; flags = ["-Dtests=false"];};
  xdg-desktop-portal = lean "xdg-desktop-portal" {
    uses = [glib json-glib fuse3 gdk-pixbuf pipewire libgudev bubblewrap systemd];
    tools = [gettext];
    # sounds of notifications are checked with GStreamer, which nothing else here wants
    before = ''
      cp -r ${source "libglnx"} subprojects/libglnx
      cp -r ${source "gvdb"} subprojects/gvdb
      chmod -R u+w subprojects
      sed -i '/^gst_pbutils_dep/d' meson.build
      sed -i '/^xdp_validate_sound = /,/^)/d' src/meson.build
    '';
    flags = ["-Dgudev=enabled" "-Dsystemd=enabled" "-Dtests=disabled" "-Dsandboxed-image-validation=enabled" "-Dsandboxed-sound-validation=disabled"];
  };
  xdg-desktop-portal-gtk = lean "xdg-desktop-portal-gtk" {
    uses = [gtk3 xdg-desktop-portal gsettings-desktop-schemas];
    tools = [gettext];
    flags = ["-Dsettings=enabled" "-Dappchooser=enabled" "-Dlockdown=enabled"];
  };

  # ---- what is what, and what opens it

  shared-mime-info = lean "shared-mime-info" {uses = [glib libxml2]; tools = [gettext]; flags = ["-Dbuild-translations=false" "-Dbuild-tests=false" "-Dbuild-spec=false" "-Dupdate-mimedb=false"];};
  desktop-file-utils = lean "desktop-file-utils" {uses = [glib];};
  hicolor-icon-theme = lean "hicolor-icon-theme" {};
  # its manual is made with tools that are not here, so --help says little
  xdg-utils = p "xdg-utils" {
    build = ''
      ./configure --prefix=/usr
      cd scripts
      for f in desc/*.xml; do n=$(basename $f .xml); printf 'Name\n\n%s\n\nSynopsis\n\nsee https://www.freedesktop.org/wiki/Software/xdg-utils\n' $n >$n.txt; done
      make scripts
      make install DESTDIR=/build/out
    '';
  };
  lmdb = p "lmdb" {
    before = "cd libraries/liblmdb";
    how = "make";
    flags = ["prefix=/usr" "CC=clang" "AR=llvm-ar" "LDFLAGS=-Wl,-soname,liblmdb.so"];
  };

  # ---- windows of X11

  font-util = p "font-util" {tools = [pkgconf util-macros];};
  libfontenc = p "libfontenc" {uses = [xorgproto]; tools = [pkgconf font-util util-macros];};
  libxfont2 = p "libxfont2" {uses = [xorgproto libfontenc freetype]; tools = [pkgconf xtrans util-macros];};
  libxcvt = lean "libxcvt" {};
  xkbcomp = p "xkbcomp" {uses = [libx11 libxkbfile xkeyboard-config]; tools = [pkgconf util-macros bison];};
  xwayland = lean "xwayland" {
    uses = [wayland libxcvt pixman libxkbfile libxfont2 libxau libxdmcp libxshmfence libdrm openssl xkbcomp mesa libepoxy libglvnd];
    tools = [xtrans xorgproto wayland-protocols font-util];
    flags = [
      "-Dglamor=true" "-Dglx=true" "-Ddri3=true" "-Dxvfb=false" "-Dxwayland_ei=false" "-Dlibdecor=false" "-Dsha1=libcrypto" "-Dxdmcp=false" "-Dxdm-auth-1=false"
      "-Dsystemd_notify=false" "-Dxselinux=false" "-Ddocs=false" "-Ddevel-docs=false" "-Ddocs-pdf=false" "-Dxkb_dir=/usr/share/X11/xkb" "-Ddefault_font_path=built-ins"
    ];
  };

  # ---- GTK

  gdk-pixbuf = lean "gdk-pixbuf" {
    uses = [glib libpng libjpeg-turbo shared-mime-info];
    tools = [gettext];
    flags = ["-Dpng=enabled" "-Djpeg=enabled" "-Dgif=enabled" "-Dbuiltin_loaders=all" "-Dman=false" "-Dtests=false" "-Dinstalled_tests=false"];
  };
  at-spi2-core = lean "at-spi2-core" {
    uses = [glib dbus libxml2 libx11 libxtst libxi systemd];
    tools = [gettext];
    flags = ["-Dx11=enabled" "-Dgtk2_atk_adaptor=false" "-Ddefault_bus=dbus-broker" "-Ddbus_broker=/usr/bin/dbus-broker-launch" "-Ddbus_daemon=/usr/bin/dbus-daemon"];
    after = "rm -r /build/out/etc /build/out/usr/lib/python3.14"; # who needs it starts it, over D-Bus
  };
  gtk3 = lean "gtk3" {
    uses = [glib pango gdk-pixbuf at-spi2-core libepoxy fribidi wayland libxkbcommon libxi libxrandr libxcursor libxcomposite libxdamage libxinerama gsettings-desktop-schemas shared-mime-info hicolor-icon-theme];
    tools = [gettext wayland-protocols];
    flags = ["-Dintrospection=false" "-Ddemos=false" "-Dexamples=false" "-Dtests=false" "-Dprint_backends=file" "-Dcolord=no" "-Dbuiltin_immodules=all"];
    after = "rm -r /build/out/etc";
  };
  cargo-c = p "cargo-c" {how = "cargo"; uses = [openssl]; tools = [perl];};
  # the program by cargo, which leaves what the library needs to be built
  librsvg = p "librsvg" {
    how = "cargo";
    crate = "rsvg_convert";
    uses = [cairo pango gdk-pixbuf libxml2 harfbuzz freetype glib];
    tools = [cargo-c meson];
    after = ''
      meson setup /build/made --prefix=/usr --libdir=lib --buildtype=release -Dauto_features=disabled -Dtriplet=x86_64-unknown-linux-gnu -Dpixbuf=enabled -Dpixbuf-loader=enabled -Drsvg-convert=disabled -Dtests=false
      ninja -C /build/made -j$NIX_BUILD_CORES
      DESTDIR=/build/out meson install -C /build/made --no-rebuild
      sed -i '/^Libs.private/d' /build/out/usr/lib/pkgconfig/librsvg-2.0.pc # for static linking, and in another order each time
    '';
  };
}
