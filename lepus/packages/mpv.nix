pin: final: _: {
  mpv-release = final.llvmStdenv.mkDerivation {
    pname = "mpv";
    inherit (pin) version;
    src = final.fetchgit {inherit (pin) url rev hash;};

    env = final.tune;
    strictDeps = true;
    mesonBuildType = "release";
    mesonAutoFeatures = "disabled";

    postPatch = ''
      patchShebangs --build TOOLS/*.py
    '';

    nativeBuildInputs = with final; [docutils meson ninja pkg-config python3];

    buildInputs = with final; [
      curl
      ffmpeg-release
      lcms2
      libarchive
      libass
      libbluray
      libjpeg
      libplacebo-release
      libuchardet
      luajit
      vulkan-headers
      vulkan-loader
      zimg
      zlib
    ];

    mesonFlags = [
      "-Db_lto=true"
      "-Db_lto_mode=thin"
      "-Dbuild-date=false"
      "-Dgl=disabled"
      "-Dlua=luajit"
      "-Dcplugins=enabled"
      "-Diconv=enabled"
      "-Djpeg=enabled"
      "-Dlcms2=enabled"
      "-Dlibavdevice=enabled"
      "-Dlibarchive=enabled"
      "-Dlibbluray=enabled"
      "-Dlibcurl=enabled"
      "-Dmanpage-build=enabled"
      "-Duchardet=enabled"
      "-Dvector=enabled"
      "-Dvulkan=enabled"
      "-Dzimg=enabled"
      "-Dzlib=enabled"
      "-Dcocoa=enabled"
      "-Dcoreaudio=enabled"
      "-Davfoundation=enabled"
      "-Dmacos-10-15-4-features=enabled"
      "-Dmacos-11-features=enabled"
      "-Dmacos-11-3-features=enabled"
      "-Dmacos-12-features=enabled"
      "-Dmacos-media-player=enabled"
      "-Dswift-build=enabled"
      "-Dvideotoolbox-pl=enabled"
    ];

    postBuild = ''
      (cd .. && python3 TOOLS/osxbundle.py -s build/mpv)
    '';

    postInstall = ''
      mkdir $out/Applications
      mv ../build/mpv.app $out/Applications
      printf '#!/bin/sh\nexec %s "$@"\n' $out/Applications/mpv.app/Contents/MacOS/mpv > $out/bin/mpv
    '';

    postFixup = ''
      find $out/Applications -name .gitkeep -delete
      codesign --force --sign - $out/Applications/mpv.app
    '';
  };
}
