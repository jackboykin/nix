pin: final: _: {
  tailscale-app = final.stdenvNoCC.mkDerivation {
    pname = "tailscale-app";
    inherit (pin) version;

    src = final.verify.developerId pin {
      team = "W5364U7YZB";
      paths = ["Tailscale.app"];
    };

    sourceRoot = ".";

    nativeBuildInputs = [final.unzip final.makeBinaryWrapper];

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -R Tailscale.app $out/Applications
      makeWrapper $out/Applications/Tailscale.app/Contents/MacOS/Tailscale $out/bin/tailscale
      runHook postInstall
    '';

    meta = {
      mainProgram = "tailscale";
      mainDarwinApp = "Tailscale.app";
    };
  };
}
