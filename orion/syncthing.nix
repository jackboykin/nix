_: let
  kept = {
    type = "trashcan";
    params.cleanoutDays = "30";
  };
in {
  services.syncthing = {
    enable = true;
    user = "jack";
    group = "users";
    dataDir = "/home/jack";

    settings = {
      options = {
        globalAnnounceEnabled = false;
        localAnnounceEnabled = false;
        relaysEnabled = false;
        natEnabled = false;
        urAccepted = -1;
      };

      devices.lepus = {
        id = "CJT2HIX-J66ANLE-GZMFQOT-BPJFRCF-4A3RIA4-PJ5Q7EN-SNXN7MA-TJHHJQF";
        addresses = ["tcp://100.110.102.28:22000"];
      };

      folders = {
        ago = {
          path = "/home/jack/.local/share/ago";
          devices = ["lepus"];
        };
        core = {
          path = "/home/jack/Documents/core";
          devices = ["lepus"];
          versioning = kept;
          ignorePatterns = [
            ".obsidian/workspace.json"
            ".obsidian/workspace-mobile.json"
          ];
        };
        grimoire = {
          path = "/home/jack/.grimoire";
          devices = ["lepus"];
          versioning = kept;
        };
      };
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [22000];
}
