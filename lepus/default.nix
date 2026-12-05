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
    defaults = {
      NSGlobalDomain = {
        InitialKeyRepeat = 15;
        KeyRepeat = 1;
      };
      CustomUserPreferences.NSGlobalDomain.AppleActionOnDoubleClick = "Fill";
      WindowManager.EnableTiledWindowMargins = false;
      dock.tilesize = 56;
      finder = {
        AppleShowAllFiles = true;
        FXPreferredViewStyle = "Nlsv";
      };
    };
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

  environment.systemPackages = [pkgs.bramble];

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

  claude.memory.stel = "Developer/stel";

  programs.ssh.extraConfig = lib.mkAfter ''
    Host *
      IdentityFile ~/.ssh/id_ecdsa_sk_rk_lepus-ssh
      SecurityKeyProvider /usr/lib/ssh-keychain.dylib
  '';
}
