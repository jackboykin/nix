{pkgs, ...}: {
  environment.systemPackages = [pkgs.rex-app];

  system.defaults.CustomUserPreferences."com.superlogical.rex" = {
    RexAppUpdateAutomation = "notify";
    SUEnableAutomaticChecks = false;
    SUAutomaticallyUpdate = false;
  };

  castle.links = {
    ".terminfo/78/xterm-rex" = "${pkgs.rex}/share/terminfo/78/xterm-rex";
    ".terminfo/72/rex" = "${pkgs.rex}/share/terminfo/72/rex";
  };
}
