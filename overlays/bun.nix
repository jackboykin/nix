pin: final: _: let
  hosts = {
    linux = {
      src = final.verify.pgpSums pin {
        sums = "${dirOf pin.url}/SHASUMS256.txt.asc";
        key = ../keys/bun.asc;
      };
      nativeBuildInputs = [final.unzip final.autoPatchelfHook];
    };
    darwin = {
      src = final.verify.developerId pin {
        team = "7FRXF46ZSN";
        paths = ["bun-darwin-aarch64/bun"];
      };
      nativeBuildInputs = [final.unzip];
      dontFixup = true;
    };
  };
  host = hosts.${final.stdenv.hostPlatform.parsed.kernel.name};
in {
  bun = final.stdenvNoCC.mkDerivation (host
    // {
      pname = "bun";
      inherit (pin) version;

      dontConfigure = true;
      dontBuild = true;

      installPhase = ''
        runHook preInstall
        install -Dm755 bun $out/bin/bun
        ln -s bun $out/bin/bunx
        runHook postInstall
      '';
    });
}
