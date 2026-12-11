{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  address = config.hardware.stel-session.address;
  path = lib.makeBinPath (with pkgs; [coreutils gnugrep kmod systemd]);
in {
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "gpu" ''
      if [ $# -eq 0 ]; then
        exec basename "$(readlink /sys/bus/pci/devices/${address}/driver || echo none)"
      fi
      exec run0 env PATH=${path} PCI_ADDR=${address} ${pkgs.bash}/bin/bash -c '
        [ "$1" = amdgpu ] || systemctl stop rustingstrata
        exec ${pkgs.bash}/bin/bash ${inputs.stel}/scripts/card.sh bind "$1"
      ' gpu "$1"
    '')
  ];
}
