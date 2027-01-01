# which of several it is. They differ in every way one view can from another: what runs, listens, waits or is early has
# another name, something is no longer wanted, and boot-good says something else. What is stopped by hand is the same
which: {lib, ...}: let
  runs.serviceConfig.ExecStart = "/usr/bin/sleep infinity";
  units = by: {
    services = {
      "runs-${which}" = runs // {wantedBy = [by];};
      leaves = runs // {wantedBy = lib.optional (which == "a") by;};
      stopped = runs // {wantedBy = [by];};
      "asks-${which}" = runs;
      "nightly-${which}" = {
        startAt = "daily";
        script = "true";
      };
    };
    sockets."asks-${which}" = {
      wantedBy = ["sockets.target"];
      socketConfig.ListenStream = "%t/asks-${which}";
    };
  };
in {
  environment.usr."share/which" = builtins.toFile "which" "${which}\n";
  systemd = lib.mkMerge [
    (units "multi-user.target")
    {
      user = units "default.target";
      services = {
        "early-${which}" = {
          early = true;
          script = "true";
        };
        boot-good.description = which;
      };
    }
  ];
}
