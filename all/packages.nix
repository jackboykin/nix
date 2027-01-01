{pkgs, ...}: let
  toml = pkgs.formats.toml {};
  ours =
    if pkgs.stdenv.hostPlatform.isDarwin
    then [
      (pkgs.aspellWithDicts (d: [d.en]))
      (pkgs.rust-bin.stable.latest.minimal.override {
        extensions = ["clippy" "rustfmt" "rust-analyzer" "rust-src"];
      })
      pkgs.zigpkgs.stable
      pkgs.zigpkgs.nightly
      pkgs.zigpkgs.zls
    ]
    else with pkgs; [aspell-en rust-more zig zig-nightly zls];
in {
  users.users.jack.packages =
    ours
    ++ (with pkgs; [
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
      nh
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
    ]);

  castle.links = {
    ".npmrc" = pkgs.writeText "npmrc" "ignore-scripts=true\n";

    ".config/uv/uv.toml" = toml.generate "uv.toml" {
      python-downloads = "never";
      python-preference = "only-system";
    };
  };
}
