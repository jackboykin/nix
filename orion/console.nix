{pkgs, ...}: {
  boot.kernelParams = ["consoleblank=600"];
  services.logind.settings.Login.IdleActionSec = "10min";
  security.pam.services.physlock = {};

  systemd.services.console-lock = {
    description = "Lock the consoles when the one in front sits idle";
    wantedBy = ["multi-user.target"];
    path = [pkgs.physlock];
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
