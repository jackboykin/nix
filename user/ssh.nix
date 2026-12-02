{pkgs, ...}: {
  users.users.jack.packages = [pkgs.openssh];

  programs.ssh.extraConfig = ''
    HostKeyAlgorithms -rsa-sha2-*

    Host opnsense
      HostName 192.168.1.1
      User root

    Host greta
      HostName 192.168.1.161
      User greta

    Host opnsense greta
      ControlMaster auto
      ControlPath ~/.ssh/control-%C
      ControlPersist 2h
  '';
}
