{pkgs, ...}: {
  users.users.jack.packages = [pkgs.writ];

  security = {
    sudo.enable = false;
    run0.enable = true;
    wrappers = {
      su.enable = false;
      sg.enable = false;
      newgrp.enable = false;
    };
    polkit.extraConfig = ''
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
  };

  environment = {
    sessionVariables.SYSTEMD_TINT_BACKGROUND = "0";
    etc."writ/signers".source = ../keys/psigs.pub;
  };
  systemd.tmpfiles.rules = ["d /run/grant 0755 jack - -"];
}
