src: final: prev: let
  inherit (prev) lib;
  patches = "${src}/scripts/patches";
  vt = final.libghostty-vt.overrideAttrs (old: {
    patches = map (name: "${patches}/${name}") (lib.filter
      (lib.hasPrefix "libghostty-vt-${old.version}-")
      (lib.attrNames (builtins.readDir patches)));
  });
  modules = with final.qt6; [
    qtdeclarative
    qtshadertools
    qtsvg
    qtwayland
  ];
in {
  little-arms = final.rustPlatform.buildRustPackage {
    pname = "little-arms";
    version = src.shortRev;
    inherit src;

    cargoLock.lockFile = "${src}/Cargo.lock";
    cargoBuildFlags = ["-p" "little-arms"];

    nativeBuildInputs = [
      final.pkg-config
      final.qt6.wrapQtAppsHook
    ];

    buildInputs =
      [
        final.libxkbcommon
        final.qt6.qtbase
        final.wayland
      ]
      ++ modules;

    nativeCheckInputs = [final.openssh];

    env.LIBGHOSTTY_VT_DIR = vt;

    preBuild = ''
      export QMAKE=${final.qt6.env "little-arms-qt" modules}/bin/qmake
    '';

    qtWrapperArgs = ["--prefix PATH : ${lib.makeBinPath [final.libnotify]}"];

    postInstall = ''
      install -Dm644 packaging/little-arms.desktop -t $out/share/applications
      install -Dm644 packaging/icons/little-arms.svg -t $out/share/icons/hicolor/scalable/apps
    '';

    meta.mainProgram = "little-arms";
  };
}
