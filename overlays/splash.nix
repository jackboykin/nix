pin: final: _: {
  splash = final.stdenvNoCC.mkDerivation {
    pname = "splash";
    inherit (pin) version;

    src = final.fetchurl {inherit (pin) url hash;};

    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/libexec $out/bin
      cp -R . $out/libexec/splash
      cat > $out/bin/splash <<SH
      #!/bin/sh
      export PYTHONDONTWRITEBYTECODE=1
      exec $out/libexec/splash/python/bin/python3 -s -u $out/libexec/splash/install/launcher.py "\$@"
      SH
      chmod 755 $out/bin/splash
      install -Dm644 install/completions/_splash $out/share/zsh/site-functions/_splash
      runHook postInstall
    '';

    meta.mainProgram = "splash";
  };
}
