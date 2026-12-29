{
  lib,
  pkgs,
  ...
}: {
  systemd.user.services.kite = {
    description = "in yesterday's sky";
    startAt = "hourly";
    enableDefaultPath = false;
    unitConfig.ConditionUser = "jack";
    serviceConfig = {
      Type = "oneshot";
      ExecCondition = "${lib.getExe pkgs.bash} -c '(( SRANDOM %% 168 == 0 ))'";
      ExecStart = ''${lib.getExe pkgs.claude-code} --name kite -p "/kite You woke by yourself. Nobody is here and nothing is needed."'';
      WorkingDirectory = "%h/core/claude";
      TimeoutStartSec = "3h";
      Nice = 10;
      InaccessiblePaths = ["-%h/.config/gh" "-%h/.ssh" "-%t/writ-agent" "-%t/rex"];
      ReadOnlyPaths = ["%h/core"];
      ReadWritePaths = ["%h/core/claude" "%h/core/grimoire/skills/strip"];
    };
  };

  systemd.user.timers.kite.timerConfig.RandomizedDelaySec = "1h";
}
