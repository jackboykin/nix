src: final: prev: let
  inherit (prev) lib;
  inherit (final.stdenv) hostPlatform;
  sources = lib.importJSON "${src}/sources.json";
  source = sources.systems.${hostPlatform.system};
in {
  rex = final.stdenvNoCC.mkDerivation {
    pname = "rex";
    inherit (sources) version;

    src = final.fetchurl {inherit (source) url sha256;};
    sourceRoot = ".";

    nativeBuildInputs =
      lib.optional hostPlatform.isLinux final.patchelf
      ++ lib.optional (lib.hasSuffix ".zip" source.url) final.unzip;

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 rex $out/bin/rex
      ln -s rex $out/bin/rex-open
      ${lib.optionalString hostPlatform.isLinux ''
        patchelf --set-rpath ${lib.makeLibraryPath [final.glibc final.pam]} $out/bin/rex
        patchelf --set-interpreter ${final.stdenv.cc.bintools.dynamicLinker} $out/bin/rex
      ''}
      for name in x/xterm-rex 78/xterm-rex r/rex 72/rex; do
        install -Dm644 ${src}/xterm-rex.bin $out/share/terminfo/$name
      done
      install -Dm644 ${src}/50-rex.conf $out/share/rex/ssh_config.d/50-rex.conf
      runHook postInstall
    '';

    meta.mainProgram = "rex";
  };
}
