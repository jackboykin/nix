{
  config,
  pkgs,
  ...
}: {
  security.pam.services.sudo_local.touchIdAuth = true;

  documentation = {
    doc.enable = false;
    info.enable = false;
  };

  environment = {
    systemPackages = [pkgs.sops pkgs.age];
    variables.SOPS_AGE_KEY_CMD = "sudo cat ${config.sops.age.keyFile}";
  };

  sops = {
    age = {
      keyFile = "/var/lib/sops-nix/key.txt";
      sshKeyPaths = [];
    };
    gnupg.sshKeyPaths = [];
  };
}
