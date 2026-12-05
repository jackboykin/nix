let
  pins = builtins.fromJSON (builtins.readFile ./pins.json);

  call = tree: inputs: let
    self =
      (import "${tree}/flake.nix").outputs (inputs // {inherit self;})
      // tree
      // {
        inherit inputs;
        _type = "flake";
      };
  in
    self;

  flake = tree: let
    file = "${tree}/flake.lock";
    lock = builtins.fromJSON (builtins.readFile file);
    name = spec:
      if builtins.isList spec
      then builtins.foldl' (at: step: name lock.nodes.${at}.inputs.${step}) lock.root spec
      else spec;
    load = at: let
      node = lock.nodes.${at};
      tree = fetchTree node.locked;
    in
      if node.flake or true
      then call tree (resolve node)
      else tree;
    resolve = node: builtins.mapAttrs (input: spec: pool.${input} or (load (name spec))) (node.inputs or {});
  in
    call tree (
      if builtins.pathExists file
      then resolve lock.nodes.${lock.root}
      else {}
    );

  inputs =
    builtins.mapAttrs (_: fetchTree) pins.sources
    // builtins.mapAttrs (_: pin: flake (fetchTree pin)) pins.flakes;

  pool =
    inputs
    // {
      charon = null;
      flake-compat = null;
      nix-github-actions = null;
      pre-commit = null;
    };

  inherit (inputs.nixpkgs) lib;

  build = {
    nixos = lib.nixosSystem;
    darwin = inputs.nix-darwin.lib.darwinSystem;
  };

  modules = dir:
    map (name: dir + "/${name}")
    (lib.filter (lib.hasSuffix ".nix") (lib.attrNames (builtins.readDir dir)));
in
  lib.mapAttrs (name: host:
    build.${host.class} {
      specialArgs = {inherit inputs;};
      modules =
        modules ./all
        ++ modules ./${name}
        ++ [
          inputs.sops-nix."${host.class}Modules".sops
          {nixpkgs.overlays = import ./overlays inputs;}
        ];
    })
  (lib.filterAttrs (_: host: host ? class) (import ./hosts.nix))
