pin: final: _: let
  inherit (final) lib;
  mesa = amd:
    final.llvmStdenv.mkDerivation {
      pname = "mesa";
      inherit (pin) version;

      src = final.fetchurl {inherit (pin) url hash;};

      strictDeps = true;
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

      buildInputs =
        (with final; [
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
        ])
        ++ lib.optionals amd (with final; [
          elfutils
          libva-minimal
          lm_sensors
        ]);

      mesonFlags =
        [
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
        ]
        ++ (
          if amd
          then [
            "-Dgallium-drivers=radeonsi,zink"
            "-Dvulkan-drivers=amd"
            "-Dvulkan-layers=device-select"
            "-Dvideo-codecs=all"
            "-Dgallium-va=enabled"
            "-Dlmsensors=enabled"
          ]
          else [
            "-Dgallium-drivers=zink"
            "-Dvulkan-drivers="
          ]
        );

      postFixup =
        ''
          substituteInPlace $out/share/glvnd/egl_vendor.d/50_mesa.json --replace-fail '"libEGL_' '"'"$out/lib/libEGL_"
          rm -r $out/include $out/lib/pkgconfig
          patchelf --add-rpath ${final.vulkan-loader}/lib $out/lib/libgallium-*.so
        ''
        + lib.optionalString amd ''
          substituteInPlace $out/share/vulkan/implicit_layer.d/*.json --replace-fail '"libVkLayer_' '"'"$out/lib/libVkLayer_"
        '';
    };
in {
  mesa-amd = mesa true;
  mesa-zink = mesa false;
}
