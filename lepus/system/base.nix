{config, ...}: {
  security.pam.services.sudo_local.touchIdAuth = true;

  environment.variables.SOPS_AGE_KEY_CMD = "sudo cat ${config.sops.age.keyFile}";

  sops = {
    age.sshKeyPaths = [];
    gnupg.sshKeyPaths = [];
  };
}
