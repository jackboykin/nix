{
  inputs,
  lib,
  ...
}: let
  darwin = [
    "nix-darwin"
    "nix-homebrew"
    "homebrew-core"
    "homebrew-cask"
  ];

  node = input: {
    key = input.outPath;
    children = lib.attrValues (removeAttrs (input.inputs or {}) darwin);
  };

  sources = lib.remove inputs.self.outPath (map (n: n.key) (builtins.genericClosure {
    startSet = [(node inputs.self)];
    operator = n: map node n.children;
  }));
in {
  system.extraDependencies = sources;

  nix.settings = {
    experimental-features = [
      "cgroups"
      "auto-allocate-uids"
    ];
    use-cgroups = true;
    auto-allocate-uids = true;
    allowed-users = ["@wheel"];
    cores = 16;
  };

  systemd = {
    slices."nix-daemon".sliceConfig.MemoryMax = "28G";
    services.nix-daemon.serviceConfig = {
      Slice = "nix-daemon.slice";
      OOMScoreAdjust = 1000;
    };
  };
}
