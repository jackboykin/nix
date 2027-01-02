{pkgs, ...}: {
  system.defaults."com.superlogical.rex".RexAppUpdateAutomation = "install";

  castle.links = {
    ".terminfo/78/xterm-rex" = "${pkgs.rex}/share/terminfo/78/xterm-rex";
    ".terminfo/72/rex" = "${pkgs.rex}/share/terminfo/72/rex";
  };
}
