src: final: _: {
  kwi = final.stdenv.mkDerivation {
    pname = "kwi";
    version = src.shortRev;
    inherit src;

    nativeBuildInputs = with final.kdePackages; [
      final.cmake
      final.ninja
      extra-cmake-modules
      wrapQtAppsHook
    ];

    buildInputs = with final.kdePackages; [
      final.libghostty-vt
      kcolorscheme
      kconfig
      kcoreaddons
      kdbusaddons
      kguiaddons
      ki18n
      kiconthemes
      kio
      kirigami
      kirigami-addons
      kirigami-app-components
      kitemmodels
      knotifications
      kparts
      kpty
      kwidgetsaddons
      kwindowsystem
      kxmlgui
      qqc2-desktop-style
      qtbase
      qtdeclarative
      qtshadertools
      qtsvg
    ];

    meta.mainProgram = "kwi";
  };
}
