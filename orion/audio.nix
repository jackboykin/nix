{pkgs, ...}: let
  inherit (pkgs) pipewire wireplumber;
in {
  users.users.rtkit = {};

  environment = {
    systemPackages = [pipewire wireplumber pkgs.rtkit];
    etc = {
      "alsa/conf.d/50-pipewire.conf".source = "${pipewire}/share/alsa/alsa.conf.d/50-pipewire.conf";
      "alsa/conf.d/99-pipewire-default.conf".source = "${pipewire}/share/alsa/alsa.conf.d/99-pipewire-default.conf";

      "pipewire/pipewire.conf.d/99-sample-rates.conf".text = ''
        context.properties = { default.clock.allowed-rates = [ 44100 48000 ] }
      '';
      "xdg/wireplumber/wireplumber.conf.d/99-sample-rates.conf".text = ''
        monitor.alsa.rules = [
          {
            matches = [ { node.name = "~alsa_output.*" } ]
            actions = { update-props = { audio.allowed-rates = "44100,48000" } }
          }
        ]
      '';
    };
  };
  systemd = {
    services.rtkit-daemon.serviceConfig = {
      LockPersonality = true;
      MemoryDenyWriteExecute = true;
      NoNewPrivileges = true;
      PrivateDevices = true;
      PrivateTmp = "disconnected";
      ProtectClock = true;
      ProtectControlGroups = "strict";
      ProtectHome = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectSystem = "strict";
      RestrictAddressFamilies = "AF_UNIX";
      IPAddressDeny = "any";
      RestrictNamespaces = true;
      RestrictSUIDSGID = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = ["@system-service" "@mount"];
      UMask = "0777";
    };
    user = {
      sockets = {
        pipewire.wantedBy = ["sockets.target"];
        pipewire-pulse.wantedBy = ["sockets.target"];
      };
      services = {
        pipewire.bindsTo = ["dbus.service"];
        wireplumber.wantedBy = ["pipewire.service"];
      };
    };
  };
}
