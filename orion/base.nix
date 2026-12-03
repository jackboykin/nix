{
  config,
  pkgs,
  ...
}: {
  time.timeZone = "America/Chicago";
  i18n.defaultLocale = "en_US.UTF-8";

  environment = {
    systemPackages = [pkgs.sbctl];
    defaultPackages = [];
    etc."ssl/cert.pem".source = config.security.pki.caBundle;
    sessionVariables.SOPS_AGE_KEY_CMD = "sh -c 'run0 cat ${config.sops.age.keyFile} </dev/tty'";
  };

  programs.nano.enable = false;
  system.tools.nixos-option.enable = false;
  documentation.nixos.enable = false;

  services.journald.settings.Journal.SystemMaxUse = "256M";

  systemd = {
    settings.Manager = {
      DefaultIPAccounting = false;
      DefaultIOAccounting = false;
    };
    oomd = {
      enableSystemSlice = true;
      enableUserSlices = true;
    };
    slices."user".sliceConfig = {
      ManagedOOMMemoryPressureLimit = "60%";
      ManagedOOMSwap = "kill";
    };
  };
}
