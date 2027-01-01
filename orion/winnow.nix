_: {
  systemd = {
    services.winnow = {
      startAt = "daily";
      script = ''
        nix-env -p /nix/var/nix/profiles/system --delete-generations +4
        systemctl restart views
        nix-collect-garbage
        nix-store --optimise
      '';
    };
    timers.winnow.timerConfig.Persistent = true;
  };
}
