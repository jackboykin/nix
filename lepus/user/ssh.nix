{
  lib,
  pkgs,
  ...
}: {
  users.users.jack.packages = [pkgs.openssh];

  programs.ssh.extraConfig = lib.mkAfter ''
    Host *
      ControlPath ~/.ssh/control-%C
      IdentityFile ~/.ssh/id_ecdsa_sk_rk_lepus-ssh
      SecurityKeyProvider /usr/lib/ssh-keychain.dylib
  '';
}
