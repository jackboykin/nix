{config, ...}: let
  inherit (config.users.users.jack) home;

  devices = {
    nixos-orion = {
      id = "DPKTSEQ-TB4RY4F-SXGHKZJ-M4N7JGA-5AWYDB2-D3K6MAS-VFCX2VK-D52QZQW";
      addresses = ["tcp://100.118.194.113:22000"];
    };
    lepus = {
      id = "CJT2HIX-J66ANLE-GZMFQOT-BPJFRCF-4A3RIA4-PJ5Q7EN-SNXN7MA-TJHHJQF";
      addresses = ["tcp://100.110.102.28:22000"];
    };
  };
  peers = removeAttrs devices [config.networking.hostName];

  kept = {
    type = "trashcan";
    params.cleanoutDays = "30";
  };
in {
  services.syncthing.settings = {
    options = {
      globalAnnounceEnabled = false;
      localAnnounceEnabled = false;
      relaysEnabled = false;
      natEnabled = false;
      urAccepted = -1;
    };

    devices = peers;

    folders = {
      ago = {
        path = "${home}/.local/share/ago";
        devices = builtins.attrNames peers;
      };
      core = {
        path = "${home}/Documents/core";
        devices = builtins.attrNames peers;
        versioning = kept;
        ignorePatterns = [
          ".obsidian/workspace.json"
          ".obsidian/workspace-mobile.json"
        ];
      };
      grimoire = {
        path = "${home}/.grimoire";
        devices = builtins.attrNames peers;
        versioning = kept;
      };
    };
  };
}
