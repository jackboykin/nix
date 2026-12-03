pin: final: _: {
  zed-editor = final.stdenvNoCC.mkDerivation {
    pname = "zed-editor";
    inherit (pin) version;

    src = final.verify.developerId pin {
      team = "MQ55VZLNZQ";
      paths = ["*.app"];
    };

    sourceRoot = ".";

    nativeBuildInputs = [final._7zz final.makeBinaryWrapper];

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      app=$(echo *.app)
      mkdir -p $out/Applications
      cp -R "$app" $out/Applications
      makeWrapper "$out/Applications/$app/Contents/MacOS/cli" $out/bin/zed
      runHook postInstall
    '';

    meta.mainProgram = "zed";
  };
}
