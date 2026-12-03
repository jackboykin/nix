_: {
  services.ntpd-rs = {
    enable = true;
    useNetworkingTimeServers = false;
    settings.source =
      map (address: {
        mode = "nts";
        inherit address;
      }) [
        "nts.meta.com"
        "time.cloudflare.com"
        "time.web-clock.ca"
        "ntp.quantum5.ca"
        "ntp2.wiktel.com"
        "ptbtime1.ptb.de"
        "time.metrologie.at"
        "nts.netnod.se"
      ];
  };
}
