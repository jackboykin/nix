src: final: _: {
  rustingstrata = final.rustPlatform.buildRustPackage {
    pname = "rustingstrata";
    version = src.shortRev;
    inherit src;

    cargoLock.lockFile = "${src}/Cargo.lock";

    nativeBuildInputs = [final.pkg-config];
    buildInputs = [final.oniguruma];
    env = {
      RUSTFLAGS = "-C target-cpu=znver4";
      RUSTONIG_SYSTEM_LIBONIG = true;
    };

    doCheck = false;

    postFixup = ''
      patchelf --add-rpath ${final.vulkan-loader}/lib $out/bin/rustingstrata
    '';

    meta.mainProgram = "rustingstrata";
  };
}
