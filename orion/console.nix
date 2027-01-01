{pkgs, ...}: {
  boot.line = ["consoleblank=600"];
  security.wrappers.physlock.source = "${pkgs.physlock.package}/bin/physlock";
  systemd.conf.logind.Login = {
    IdleActionSec = "10min";
    KillUserProcesses = false;
  };

  systemd.services.console-lock = {
    description = "Lock the consoles when the one in front sits idle";
    wantedBy = ["multi-user.target"];
    serviceConfig.Restart = "always";
    script = ''
      while sleep 15; do
        s=$(loginctl show-seat seat0 -p ActiveSession --value)
        [ -n "$s" ] || continue
        [ "$(loginctl show-session "$s" -p Type --value)" = tty ] || continue
        [ "$(loginctl show-session "$s" -p IdleHint --value)" = yes ] || continue
        physlock -m
        touch -a "/dev/$(loginctl show-session "$s" -p TTY --value)"
      done
    '';
  };
}
