src: final: _: {
  nib = final.callPackage "${src}/nix/package.nix" {};

  nib-zed =
    (final.callPackage "${src}/nix/zed-extension.nix" {
      toolchain = final.rust-bin.stable.latest.minimal.override {targets = ["wasm32-wasip2"];};
    })
    .overrideAttrs {
      postInstall = ''
        printf '\n[lib]\nkind = "Rust"\n' >> $out/extension.toml
      '';
    };
}
