{config, ...}: {
  launchd.user.agents.memo.serviceConfig = {
    ProgramArguments = config.memo.serve;
    KeepAlive = true;
    RunAtLoad = true;
  };
}
