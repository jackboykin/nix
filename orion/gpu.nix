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
        held=$(systemctl is-active amdgpu.target)
        [ "$1" = amdgpu ] || systemctl stop amdgpu.target
        ${pkgs.bash}/bin/bash ${inputs.stel}/scripts/card.sh bind "$1" && exit
        [ "$held" != active ] || systemctl start amdgpu.target
        exit 1
      ' gpu "$1"
    '')
  ];

  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="renderD*", KERNELS=="${address}", DRIVERS=="amdgpu", TAG+="systemd", ENV{SYSTEMD_ALIAS}="/dev/gpu/amdgpu", ENV{SYSTEMD_WANTS}+="amdgpu.target"
  '';

  systemd.targets.amdgpu = {
    description = "the card on amdgpu";
    bindsTo = ["dev-gpu-amdgpu.device"];
    after = ["dev-gpu-amdgpu.device"];
    conflicts = ["stel-vfio-lend.service"];
    before = ["stel-vfio-lend.service"];
  };
}
