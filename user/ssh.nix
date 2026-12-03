_: {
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

      Host opnsense
        HostName 100.95.157.64
        User root

      Host greta
        HostName 100.81.179.95
        User greta

      Host opnsense greta
        ControlMaster auto
        ControlPersist 2h

      Host *
        ControlPath ~/.ssh/control-%C
    '';
  };
}
