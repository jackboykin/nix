{
  config,
  lib,
  ...
}: let
  dynamicUsers =
    lib.attrNames
    (lib.filterAttrs
      (_: s: builtins.elem (s.serviceConfig.DynamicUser or false) [true "true" "yes" 1])
      config.systemd.services);
  statics = [
    "ntpd-rs"
    "rustingstrata"
  ];
in {
  services.nscd.enable = false;
  system.nssModules = lib.mkForce [];
  system.nssDatabases = {
    passwd = lib.mkForce ["files"];
    group = lib.mkForce ["files"];
    shadow = lib.mkForce ["files"];
    hosts = lib.mkForce ["files" "dns"];
  };

  systemd.services = lib.genAttrs statics (name: {
    serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = lib.mkForce name;
      Group = lib.mkForce name;
    };
  });
  users.users = lib.genAttrs statics (name: {
    isSystemUser = true;
    group = name;
  });
  users.groups = lib.genAttrs statics (_: {});

  assertions = [
    {
      assertion = dynamicUsers == [];
      message = "nss: DynamicUser needs nss-systemd, which this config omits: ${toString dynamicUsers}";
    }
  ];
}
