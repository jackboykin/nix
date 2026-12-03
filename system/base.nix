{pkgs, ...}: {
  documentation = {
    doc.enable = false;
    info.enable = false;
  };

  environment.systemPackages = [
    pkgs.sops
    pkgs.age
  ];

  sops = {
    defaultSopsFile = ../secrets/secrets.yaml;
    age.keyFile = "/var/lib/sops-nix/key.txt";
  };
}
