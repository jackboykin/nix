pin: final: _: {
  mesa-amd = final.llvmStdenv.mkDerivation {
    pname = "mesa";
    inherit (pin) version;

    src = final.fetchurl {inherit (pin) url hash;};

    # gitlab.freedesktop.org/mesa/mesa/-/blob/main/src/gallium/drivers/zink/zink_screen.c; drop once mesa or stel carries them
    patches = [
      ../patches/mesa-zink-no-total-memory.patch
      ../patches/mesa-zink-lowered-yuv-modifiers.patch
      ../patches/mesa-zink-stel-implicit-linear.patch
      ../patches/mesa-zink-one-fence-a-batch.patch
      ../patches/mesa-zink-keep-dmabuf.patch
    ];

    env =
      final.lib.mapAttrs (_: flags: "${flags} -g") final.tune
      // {LDFLAGS = "-Wl,--build-id=sha1";};
    strictDeps = true;
    mesonBuildType = "release";
    separateDebugInfo = true;
    mesonAutoFeatures = "disabled";

    postPatch = ''
      patchShebangs .
    '';

    nativeBuildInputs = with final; [
      bison
      flex
      (lib.getBin glslang)
      meson
      ninja
      pkg-config
      (python3.withPackages (p: [p.mako p.packaging p.ply p.pycparser p.pyyaml]))
      wayland-scanner
    ];

    buildInputs = with final; [
      expat
      libdisplay-info
      libdrm
      libgbm
      libglvnd
      libx11
      libxcb
      libxcb-keysyms
      libxext
      libxfixes
      libxrandr
      libxshmfence
      libxxf86vm
      udev
      wayland
      wayland-protocols
      xorgproto
      zlib
      zstd
      elfutils
      libva-minimal
      lm_sensors
    ];

    mesonFlags = [
      "--sysconfdir=/etc"
      "-Db_ndebug=true"
      "-Dplatforms=x11,wayland"
      "-Dgallium-extra-hud=true"
      "-Dlibgbm-external=true"
      "-Dallow-kcmp=enabled"
      "-Ddisplay-info=enabled"
      "-Degl=enabled"
      "-Dexpat=enabled"
      "-Dgbm=enabled"
      "-Dgles1=enabled"
      "-Dgles2=enabled"
      "-Dglvnd=enabled"
      "-Dshader-cache=enabled"
      "-Dxlib-lease=enabled"
      "-Dxmlconfig=enabled"
      "-Dzlib=enabled"
      "-Dzstd=enabled"
      "-Dgallium-drivers=radeonsi,zink"
      "-Dvulkan-drivers=amd"
      "-Dvulkan-layers=device-select"
      "-Dvideo-codecs=all"
      "-Dgallium-va=enabled"
      "-Dlmsensors=enabled"
    ];

    postFixup = ''
      substituteInPlace $out/share/glvnd/egl_vendor.d/50_mesa.json --replace-fail '"libEGL_' '"'"$out/lib/libEGL_"
      rm -r $out/include $out/lib/pkgconfig
      patchelf --add-rpath ${final.vulkan-loader}/lib $out/lib/libgallium-*.so
      substituteInPlace $out/share/vulkan/implicit_layer.d/*.json --replace-fail '"libVkLayer_' '"'"$out/lib/libVkLayer_"
    '';
  };
}
