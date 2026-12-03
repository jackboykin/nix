{
  config,
  pkgs,
  ...
}: {
  imports = [
    ../../user/castle.nix
    ../../user/btop.nix
    ../../user/carapace.nix
    ../../user/claude-code.nix
    ./ghostty.nix
    ../../user/git.nix
    ./git.nix
    ../../user/helix.nix
    ../../user/hunk.nix
    ../../user/nushell.nix
    ./nushell.nix
    ../../user/quarry.nix
    ../../user/rex.nix
    ./rex.nix
    ../../user/ssh.nix
    ./ssh.nix
    ../../user/uv.nix
    ../../user/zed.nix
    ./zed.nix
    ../../user/zoxide.nix
  ];

  users.users.jack = {
    home = "/Users/jack";
    packages = with pkgs; [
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
      uv-release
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

  system.activationScripts.postActivation.text = ''
    /usr/bin/sudo -u ${config.system.primaryUser} -H ${config.castle.apply}
  '';

  claude.settings.extraKnownMarketplaces = {
    ago.source.path = "${pkgs.ago-src}";
    quarry.source.path = "${pkgs.quarry-src}";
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
