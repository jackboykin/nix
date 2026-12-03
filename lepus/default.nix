{
  config,
  lib,
  pkgs,
  ...
}: {
  imports = [
    (lib.mkAliasOptionModule ["environment" "sessionVariables"] ["environment" "variables"])
    ./nix.nix
    ./ghostty.nix
    ./git.nix
    ./nushell.nix
    ./rex.nix
    ./syncthing.nix
    ./zed.nix
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";

  networking = {
    hostName = "lepus";
    computerName = "lepus";
    localHostName = "lepus";
  };

  system = {
    primaryUser = "jack";
    stateVersion = 7;
  };

  security.pam.services.sudo_local.touchIdAuth = true;

  sops = {
    age.sshKeyPaths = [];
    gnupg.sshKeyPaths = [];
  };

  users.users.jack = {
    home = "/Users/jack";
    packages = with pkgs; [
      openssh
      openssl
      (writeShellScriptBin "tailscale" ''exec /Applications/Tailscale.app/Contents/MacOS/Tailscale "$@"'')
      uv-release
    ];
  };

  environment = {
    systemPackages = with pkgs; [
      bramble
    ];
    variables.SOPS_AGE_KEY_CMD = "sudo cat ${config.sops.age.keyFile}";
  };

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

  castle.dirs = ["Developer"];

  claude.settings.extraKnownMarketplaces = {
    ago.source.path = "${pkgs.ago-src}";
    quarry.source.path = "${pkgs.quarry-src}";
  };

  programs.ssh.extraConfig = lib.mkAfter ''
    Host *
      ControlPath ~/.ssh/control-%C
      IdentityFile ~/.ssh/id_ecdsa_sk_rk_lepus-ssh
      SecurityKeyProvider /usr/lib/ssh-keychain.dylib
  '';
}
