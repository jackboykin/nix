# the desktop starts by itself, on a card that is none
{lib, ...}: {
  hardware.stel = lib.mkForce false;
  systemd = {
    services.plasma.wantedBy = ["multi-user.target"];
    user.services = {
      plasma-plasmashell.environment = lib.mkForce {};
      # whoever looks for something from there on finds the whole store
      "app-org.kde.spectacle".serviceConfig.WorkingDirectory = "/";
    };
  };
}
