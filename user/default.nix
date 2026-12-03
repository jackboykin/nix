{
  config,
  pkgs,
  ...
}: let
  inherit (config.users.users.jack) home;
in {
  imports = [
    ./castle.nix
    ./btop.nix
    ./carapace.nix
    ./claude-code.nix
    ./git.nix
    ./helix.nix
    ./hunk.nix
    ./nushell.nix
    ./quarry.nix
    ./rex.nix
    ./ssh.nix
    ./syncthing.nix
    ./uv.nix
    ./zed.nix
    ./zoxide.nix
  ];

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

    ".claude/CLAUDE.md" = "${home}/.grimoire/rules.md";
    ".claude/settings.json" = "${home}/.grimoire/settings.json";
    ".gemini/GEMINI.md" = "${home}/.grimoire/rules.md";
    ".claude/skills" = "${home}/.grimoire/skills";
    ".gemini/config/skills" = "${home}/.grimoire/skills";
  };
}
