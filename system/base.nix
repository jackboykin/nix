{
  config,
  pkgs,
  ...
}: let
  inherit (config.sops.age) keyFile;
in {
  documentation = {
    doc.enable = false;
    info.enable = false;
  };

  environment = {
    systemPackages = [
      pkgs.sops
      pkgs.age
    ];
    sessionVariables.SOPS_AGE_KEY_CMD =
      if pkgs.stdenv.hostPlatform.isDarwin
      then "sudo cat ${keyFile}"
      else "sh -c 'run0 cat ${keyFile} </dev/tty'";
  };

  sops = {
    defaultSopsFile = ../secrets/secrets.yaml;
    age.keyFile = "/var/lib/sops-nix/key.txt";
  };
}
