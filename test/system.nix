# orion for a virtual machine: all of it but its secrets, whose disk and network are others
{
  config,
  lib,
  pkgs,
  ...
}: let
  secrets = pkgs.runCommand "vm-secrets" {nativeBuildInputs = with pkgs; [age openssl sops];} ''
    mkdir $out
    age-keygen -o $out/key.txt
    for name in ${toString (lib.attrNames config.sops.secrets)}; do echo "$name: test"; done | grep -v ^user-password: >plain.yaml
    echo "user-password: '$(openssl passwd -6 right)'" >>plain.yaml
    SOPS_AGE_RECIPIENTS=$(age-keygen -y $out/key.txt) sops --config /dev/null -e plain.yaml >$out/secrets.yaml
  '';
in {
  boot = {
    line = ["console=ttyS0" "systemd.debug_shell=ttyS1"];
    initrd.modules = ["virtio_blk" "virtio_pci"];
  };
  networking.networks."10-vm" = "[Match]\nName=en* eth*\n\n[Network]\nDHCP=yes\n";
  sops = {
    defaultSopsFile = lib.mkForce "${secrets}/secrets.yaml";
    # not in /etc: that is the old one's still, when this one comes while it runs
    age.keyFile = lib.mkForce "${secrets}/key.txt";
  };
  environment.systemPackages = [pkgs.pamtester];
  systemd.tmpfiles.settings."/var/lib/sops-nix".d.mode = "0700";
}
