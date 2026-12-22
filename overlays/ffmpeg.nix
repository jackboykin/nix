src: final: prev: let
  inherit (prev) lib;
  inherit (final.stdenv.hostPlatform) isDarwin isLinux;

  vulkan = lib.makeLibraryPath [final.vulkan-loader];

  release = lib.removeSuffix ".git" (lib.trim (builtins.readFile "${src}/RELEASE"));

  lavcSupported = "63";
  lavc = let
    header = builtins.readFile "${src}/libavcodec/version_major.h";
    line = lib.findFirst (lib.hasPrefix "#define LIBAVCODEC_VERSION_MAJOR") null (
      lib.splitString "\n" header
    );
  in
    lib.last (lib.splitString " " line);
in {
  ffmpeg-release = assert lib.assertMsg (lavc == lavcSupported) "libavcodec ${lavcSupported} -> ${lavc}";
    final.llvmStdenv.mkDerivation {
      pname = "ffmpeg";
      version = release;
      inherit src;

      outputs = ["out" "lib"];

      env = final.tune;
      strictDeps = true;
      enableParallelBuilding = true;

      nativeBuildInputs = with final; [nasm pkg-config removeReferencesTo];

      buildInputs =
        (with final; [
          dav1d
          lame
          libjxl
          libopus
          libplacebo-release
          libvorbis
          libwebp
          libxml2
          openssl
          soxr
          svt-av1-hdr
          spirv-headers
          vulkan-headers
          vulkan-loader
          x264
          x265
          zimg
          zlib
        ])
        ++ lib.optionals isLinux (with final; [libdrm libva]);

      configurePlatforms = [];
      setOutputFlags = false;
      configureFlags =
        [
          "--prefix=${placeholder "out"}"
          "--libdir=${placeholder "lib"}/lib"
          "--shlibdir=${placeholder "lib"}/lib"
          "--incdir=${placeholder "out"}/include"
          "--datadir=${placeholder "out"}/share/ffmpeg"
          "--cc=clang"
          "--enable-lto=thin"

          "--disable-debug"
          "--disable-doc"

          "--disable-autodetect"
          "--disable-indevs"
          "--disable-outdevs"
          "--enable-indev=lavfi"
          "--disable-iconv"

          "--enable-gpl"
          "--enable-version3"
          "--enable-shared"
          "--disable-static"
          "--disable-ffplay"

          "--enable-vulkan"
          "--glslc=${lib.getExe' final.buildPackages.shaderc "glslc"}"
          "--enable-libplacebo"
          "--enable-libdav1d"
          "--enable-libopus"
          "--enable-libsvtav1"
          "--enable-libx264"
          "--enable-libx265"
          "--enable-zlib"

          "--enable-openssl"
          "--enable-libmp3lame"
          "--enable-libvorbis"
          "--enable-libjxl"
          "--enable-libwebp"

          "--enable-libxml2"
          "--enable-libsoxr"
          "--enable-libzimg"
        ]
        ++ lib.optionals isLinux ["--enable-vaapi" "--enable-libdrm"]
        ++ lib.optionals isDarwin [
          "--enable-videotoolbox"
          "--enable-audiotoolbox"
          "--extra-ldsoflags=-Wl,-rpath,${vulkan}"
        ];

      postConfigure = ''
        remove-references-to -t ${placeholder "out"} -t ${placeholder "lib"} -t ${final.buildPackages.shaderc.bin} config.h
        grep -q 'define CONFIG_AVGBLUR_VULKAN_FILTER 1' config_components.h || {
          echo "configure disabled spirv_compiler: glslc did not work" >&2
          exit 1
        }
      '';

      postFixup = lib.optionalString isLinux ''
        patchelf ${placeholder "lib"}/lib/libavutil.so --add-rpath ${vulkan}
      '';
    };
}
