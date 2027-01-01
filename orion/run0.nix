{pkgs, ...}: {
  security.polkit = ''
    polkit.addRule(function(action, subject) {
      if (subject.user != "jack") return polkit.Result.NOT_HANDLED;
      try {
        polkit.spawn(["${pkgs.writ}/bin/grant", "--check", String(subject.pid)]);
        return polkit.Result.YES;
      } catch (error) {
        return polkit.Result.NOT_HANDLED;
      }
    });
  '';

  environment = {
    sessionVariables.SYSTEMD_TINT_BACKGROUND = "0";
    usr."bin/pkttyagent" = "${pkgs.writ.package}/bin/pkttyagent";
  };
  systemd.tmpfiles.settings."/run/grant".d = {
    mode = "0755";
    user = "jack";
  };
}
