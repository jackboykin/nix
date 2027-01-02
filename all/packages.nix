{pkgs, ...}: let
  toml = pkgs.formats.toml {};
in {
  users.users.jack.packages = with pkgs; [
    aspell-en
    rust-more
    zig
    zig-nightly
    zls
    bun
    eza
    fd
    ffmpeg-release
    file
    gh
    git-absorb
    graphviz
    hyperfine
    imagemagick
    jq
    onefetch
    openssl
    poppler-utils
    ripgrep
    sequoia-sop
    sequoia-sq
    socat
    sqlite
    xxd
    yazi
    yt-dlp
    libfido2

    go
    python-release
    typescript

    alejandra
    ast-grep
    bash-language-server
    nib
    ruff
    shellcheck
    shfmt
    ty
    tombi
    vscode-langservers-extracted
    yaml-language-server

    cadical
    elan
    kissat

    dnsutils
  ];

  castle.links = {
    ".npmrc" = pkgs.writeText "npmrc" "ignore-scripts=true\n";

    ".config/uv/uv.toml" = toml.generate "uv.toml" {
      python-downloads = "never";
      python-preference = "only-system";
    };
  };
}
