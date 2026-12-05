{pkgs, ...}: let
  toml = pkgs.formats.toml {};
in {
  users.users.jack.packages = with pkgs; [
    ago
    agy
    (aspellWithDicts (d: [d.en]))
    bun
    eza
    fd
    file
    gh
    hyperfine
    jq
    minisign
    nh
    onefetch
    poppler-utils
    ripgrep
    sequoia-sop
    socat
    yazi
    libfido2

    go
    python-release
    (rust-bin.stable.latest.minimal.override {
      extensions = ["clippy" "rustfmt" "rust-analyzer" "rust-src"];
    })
    typescript
    zigpkgs.stable
    zigpkgs.nightly
    zigpkgs.zls

    alejandra
    ast-grep
    bash-language-server
    nixd
    ruff
    ty
    tombi
    vscode-langservers-extracted
    yaml-language-server
    zig-zlint

    cadical
    drat-trim
    elan
    kissat
    lean-lsp-mcp
    nauty

    dnsutils
    nmap
    rustnet
  ];

  castle.links = {
    ".npmrc" = pkgs.writeText "npmrc" "ignore-scripts=true\n";

    ".config/uv/uv.toml" = toml.generate "uv.toml" {
      python-downloads = "never";
      python-preference = "only-system";
    };
  };
}
