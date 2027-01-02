{config, ...}: {
  launchd.agents.memo = {
    command = config.memo.serve;
    more.KeepAlive = true;
  };
}
