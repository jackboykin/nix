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
    children = lib.remove null (lib.attrValues (removeAttrs (input.inputs or {}) darwin));
  };

  sources = map (n: n.key) (builtins.genericClosure {
    startSet = map node (lib.attrValues (removeAttrs inputs darwin));
    operator = n: map node n.children;
  });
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
    slices."nix-daemon".sliceConfig = {
      MemoryMax = "26G";
      TasksMax = 4096;
    };
    services.nix-daemon.serviceConfig = {
      Slice = "nix-daemon.slice";
      OOMScoreAdjust = 1000;
    };
  };
}
