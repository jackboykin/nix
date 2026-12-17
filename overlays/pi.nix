src: final: _: let
  inherit (final) lib;
  inherit (lib.importJSON "${src}/packages/coding-agent/package.json") version;
  inherit (lib.importJSON "${src}/nix/model-catalog.json") revision;
  catalog = final.fetchurl {
    name = "pi-model-catalog.json";
    url = "https://pi.dev/api/models/revisions/${revision}?types=chat,image,classifier";
    sha256 = lib.removePrefix "sha256-" revision;
  };
  inherit (final.stdenv.hostPlatform.node) arch platform;
  native = "native/${platform}/prebuilds/${platform}-${arch}";
  linux = lib.optionals (platform == "linux");
in {
  pi = final.stdenv.mkDerivation {
    pname = "pi";
    inherit version src;

    npmDeps = final.importNpmLock {npmRoot = src;};
    npmRebuildFlags = ["--ignore-scripts"];

    nativeBuildInputs =
      linux [final.autoPatchelfHook]
      ++ [
        final.bun
        final.importNpmLock.npmConfigHook
        final.makeWrapper
        final.nodejs
      ];
    buildInputs = linux [
      final.libxcb
      final.stdenv.cc.cc.lib
    ];

    buildPhase = ''
      runHook preBuild
      node packages/ai/scripts/hydrate-model-catalog.ts ${catalog}
      rm -f packages/ai/src/providers/data-json.d.ts
      npm run build:offline
      cd packages/coding-agent
      bun build --compile --aot --aot-allow-code-from-disk \
        --no-compile-autoload-bunfig --no-compile-autoload-dotenv --compile-autoload-package-json \
        ./dist/bun/cli.js ./src/utils/image-resize-worker.ts ./src/extensions/codemode/worker.ts \
        --outfile dist/pi
      npm run copy-binary-assets
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out/lib/pi
      cd dist
      cp -R pi package.json README.md CHANGELOG.md docs examples photon_rs_bg.wasm \
        theme assets export-html $out/lib/pi
      mkdir -p $out/lib/pi/${dirOf native}
      cp -R ../../tui/${native} $out/lib/pi/${native}
      makeWrapper $out/lib/pi/pi $out/bin/pi \
        --prefix PATH : ${lib.makeBinPath ([final.fd final.ripgrep] ++ linux [final.wl-clipboard])}
      runHook postInstall
    '';

    dontStrip = true;

    meta.mainProgram = "pi";
  };
}
