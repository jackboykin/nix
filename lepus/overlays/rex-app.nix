pin: final: _: {
  rex-app = final.stdenvNoCC.mkDerivation {
    pname = "rex-app";
    inherit (pin) version;

    src = final.verify.developerId pin {
      team = "AG92C3PT77";
      paths = ["Rex/Rex.app"];
    };

    sourceRoot = ".";

    nativeBuildInputs = [final._7zz];

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -R Rex/Rex.app $out/Applications
      runHook postInstall
    '';

    meta.mainDarwinApp = "Rex.app";
  };
}
