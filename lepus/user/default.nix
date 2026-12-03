{pkgs, ...}: {
  imports = [
    ./castle.nix
    ./btop.nix
    ./carapace.nix
    ./claude-code.nix
    ./ghostty.nix
    ./git.nix
    ./helix.nix
    ./hunk.nix
    ./nushell.nix
    ./quarry.nix
    ./rex.nix
    ./ssh.nix
    ./uv.nix
    ./zed.nix
    ./zoxide.nix
  ];

  users.users.jack = {
    home = "/Users/jack";
    packages = with pkgs; [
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
      openssl
      poppler-utils
      ripgrep
      sequoia-sop
      socat
      (writeShellScriptBin "tailscale" ''exec /Applications/Tailscale.app/Contents/MacOS/Tailscale "$@"'')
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
  };

  environment.systemPackages = with pkgs; [
    bramble
  ];

  homebrew = {
    casks = [
      "spotify"
      "tailscale-app"
    ];
    masApps = {
      wBlock = 6746388723;
    };
  };

  castle.dirs = ["Developer"];
  castle.links = {
    ".npmrc" = pkgs.writeText "npmrc" "ignore-scripts=true\n";
    ".claude/CLAUDE.md" = "/Users/jack/.grimoire/rules.md";
    ".gemini/GEMINI.md" = "/Users/jack/.grimoire/rules.md";
    ".claude/skills" = "/Users/jack/.grimoire/skills";
    ".gemini/config/skills" = "/Users/jack/.grimoire/skills";
  };
}
