{
  config,
  lib,
  pkgs,
  ...
}: {
  imports = [
    (lib.mkAliasOptionModule ["environment" "sessionVariables"] ["environment" "variables"])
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

  security.pam.services.sudo_local = {
    touchIdAuth = true;
    text = lib.mkBefore "auth       sufficient     ${pkgs.writ}/lib/pam/pam_writ.so";
  };

  launchd.daemons.grant.serviceConfig = {
    ProgramArguments = ["/usr/bin/install" "-d" "-o" "jack" "-m" "755" "/var/run/grant"];
    RunAtLoad = true;
  };

  sops = {
    age.sshKeyPaths = [];
    gnupg.sshKeyPaths = [];
  };

  users.knownUsers = ["jack"];

  users.users.jack = {
    uid = 501;
    shell = pkgs.nushell;
    home = "/Users/jack";
    packages = with pkgs; [
      openssl
      (writeShellScriptBin "tailscale" ''exec /Applications/Tailscale.app/Contents/MacOS/Tailscale "$@"'')
      uv-release
    ];
  };

  programs = {
    bash.enable = false;
    zsh.enable = false;
  };

  homebrew = {
    casks = [
      "spotify"
      "tailscale-app"
      "obsidian"
      "bramble"
      "tinycast"
      "zed@preview"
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
}
