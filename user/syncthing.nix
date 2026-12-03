{
  config,
  lib,
  ...
}: let
  inherit (config.users.users.jack) home;
  inherit (config.networking) hostName;

  devices = {
    nixos-orion = {
      id = "DPKTSEQ-TB4RY4F-SXGHKZJ-M4N7JGA-5AWYDB2-D3K6MAS-VFCX2VK-D52QZQW";
      addresses = ["tcp://100.118.194.113:22000"];
    };
    lepus = {
      id = "CJT2HIX-J66ANLE-GZMFQOT-BPJFRCF-4A3RIA4-PJ5Q7EN-SNXN7MA-TJHHJQF";
      addresses = ["tcp://100.110.102.28:22000"];
    };
    aether = {
      id = "SV2HF2N-MASAYVR-V6DHAIA-PWAQR4K-YRNPADF-G5AGNXP-2XKTEHU-GNHT7AH";
      addresses = ["tcp://100.81.185.71:22000"];
    };
  };
  computers = lib.remove hostName ["nixos-orion" "lepus"];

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

    devices = removeAttrs devices [hostName];

    folders = {
      ago = {
        path = "${home}/.local/share/ago";
        devices = computers;
      };
      core = {
        path = "${home}/core";
        devices = computers ++ ["aether"];
        versioning = kept;
        ignorePatterns = [
          ".obsidian/workspace.json"
          ".obsidian/workspace-mobile.json"
        ];
      };
    };
  };
}
