_: {
  programs.ssh.extraConfig = ''
    HostKeyAlgorithms -rsa-sha2-*

    Host opnsense
      HostName 100.95.157.64
      User root

    Host greta
      HostName 100.81.179.95
      User greta

    Host opnsense greta
      ControlMaster auto
      ControlPath /run/user/%i/ssh-%C
      ControlPersist 2h
  '';
}
