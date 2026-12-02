{pkgs, ...}: {
  environment.systemPackages = [pkgs.tailscale-app];

  system.defaults.CustomUserPreferences."io.tailscale.ipn.macsys" = {
    UseTailscaleDNSSettings = "never";
    SUEnableAutomaticChecks = false;
    SUAutomaticallyUpdate = false;
  };
}
