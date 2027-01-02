{
  config,
  lib,
  pkgs,
  workshop,
  ...
}: let
  inherit (config.system) build;
  inherit (config.networking) firewall hostName;
  doors = pkgs.writeText "doors" (lib.concatLines (
    lib.mapAttrsToList (name: one: "${name} runs ${
      if one.capabilities == ""
      then "as root"
      else "with ${one.capabilities}"
    }")
    config.security.wrappers
    ++ map (port: "udp ${toString port} is open") firewall.allowedUDPPorts
    ++ lib.concatLists (
      lib.mapAttrsToList (at: on: map (port: "tcp ${toString port} is open on ${at}") on.allowedTCPPorts) firewall.interfaces
    )
  ));
in {
  environment = {
    etc.os-release.text = ''
      NAME=${hostName}
      ID=${hostName}
      PRETTY_NAME="${hostName}, from 245 bytes"
    '';
    systemPackages = [
      (pkgs.writeShellScriptBin "switch-to-configuration" (
        builtins.readFile ../switch-to-configuration
      ))
    ];
  };

  systemd = {
    services.views = {
      description = "Hold on to the views one can come back to, and let go of the rest";
      wantedBy = ["multi-user.target"];
      forEveryone = true;
      serviceConfig.Type = "oneshot";
      script = ''
        cd /views
        held=/nix/var/nix/gcroots/views
        ln -sfn "/nix/store/$(readlink current)" /run/current-system
        for link in current good next; do
          name=$(readlink $link) || continue
          ln -sfn "/nix/store/$name" "$held/$name"
        done
        for root in "$held"/*; do
          name=''${root##*/}
          case $name in "$(readlink current)" | "$(readlink good)" | "$(readlink next)") continue ;; esac
          mountpoint -q "$name" || { rm "$root"; rmdir "$name" 2>/dev/null || true; }
        done
      '';
    };
    user.services.activation = {
      description = "Set up the user's home";
      wantedBy = ["default.target"];
      unitConfig.ConditionUser = "!@system";
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
    };
  };

  system.build.toplevel = pkgs.runCommand "system-${hostName}" {} ''
    mkdir -p $out/bin
    ln -s ${build.view} $out/view
    ln -s ${doors} $out/doors
    cp ${workshop.kit.into} $out/bin/switch-to-configuration
  '';
}
