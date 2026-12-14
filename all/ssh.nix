{
  lib,
  pkgs,
  ...
}: let
  hosts = import ../hosts.nix;
  logins = lib.filterAttrs (_: host: host ? user) hosts;
  seats = lib.filterAttrs (_: host: host ? class) hosts;
  hybrids = pkgs.runCommand "ssh-hybrid-kex" {} ''
    ${lib.getExe' pkgs.openssh "ssh"} -F none -G localhost \
      | sed -n 's/^kexalgorithms //p' | tr , '\n' | grep -E 'mlkem|sntrup' | paste -sd, \
      | sed 's/^/KexAlgorithms /' > $out
  '';
in {
  programs.ssh = {
    knownHosts = {
      github-ed25519 = {
        hostNames = ["github.com"];
        publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
      };
      github-ecdsa = {
        hostNames = ["github.com"];
        publicKey = "ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBEmKSENjQEezOmxkZMy7opKgwFB9nkt5YRrYMjNuG5N87uRgg6CLrbo5wAdT/y6v0mKV0U2w0WZ2YB/++Tpockg=";
      };
    };

    extraConfig = ''
      HostKeyAlgorithms -rsa-sha2-*
      Include ${hybrids}

      ${lib.concatMapAttrsStringSep "\n" (name: host: ''
          Host ${name}
            HostName ${host.address}
            User ${host.user}
        '')
        logins}
      Host ${toString (lib.attrNames seats)}
        ForwardAgent yes

      Host ${toString (lib.attrNames logins)}
        ControlMaster auto
        ControlPersist 2h

      Host *
        ControlPath ~/.ssh/control-%C
    '';
  };
}
