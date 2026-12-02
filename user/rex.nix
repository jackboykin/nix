{
  lib,
  pkgs,
  ...
}: {
  users.users.jack.packages = [pkgs.rex];
  environment.systemPackages = [pkgs.rex-app];

  system.defaults.CustomUserPreferences."com.superlogical.rex" = {
    SUEnableAutomaticChecks = false;
    SUAutomaticallyUpdate = false;
  };

  programs.ssh.extraConfig = lib.mkBefore "Include ${pkgs.rex}/share/rex/ssh_config.d/50-rex.conf\n";

  castle.links = {
    ".terminfo/78/xterm-rex" = "${pkgs.rex}/share/terminfo/78/xterm-rex";
    ".terminfo/72/rex" = "${pkgs.rex}/share/terminfo/72/rex";
  };
}
