{
  config,
  lib,
  pkgs,
  ...
}: {
  networking.hostName = "lepus";

  users.users.jack = {
    uid = 501;
    shell = pkgs.nushell;
    packages = [
      (pkgs.writeShellScriptBin "tailscale" ''exec /Applications/Tailscale.app/Contents/MacOS/Tailscale "$@"'')
      pkgs.uv
    ];
  };

  environment.etc = {
    "pam.d/sudo_local".text = ''
      auth       sufficient     ${pkgs.writ}/lib/pam/pam_writ.so
      auth       sufficient     pam_tid.so
    '';
    "sudoers.d/10-terminfo".text = "Defaults:root,%admin env_keep+=TERMINFO\n";
    "ssl/certs/ca-certificates.crt".source = "${pkgs.ca-certificates}/share/ca-certificates/ca-certificates.crt";
  };

  system = {
    primaryUser = "jack";
    start = lib.mkBefore "install -d -o jack -m 755 /var/run/grant\n";
    activate = "as_user ${config.castle.apply}\n";
  };

  castle = {
    dirs = ["Developer"];
    links = {
      ".local/bin/obsidian" = "/Applications/Obsidian.app/Contents/MacOS/obsidian-cli";
      ".local/bin/zed-preview" = "/Applications/Zed Preview.app/Contents/MacOS/cli";
    };
  };
}
