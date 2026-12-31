let
  pins = builtins.fromJSON (builtins.readFile ./pins.json);

  fetch = pin:
    if pin.type == "git"
    then fetchTree pin
    else
      pin
      // {
        inherit (fetchTree pin) lastModifiedDate shortRev;
        outPath = fetchTarball {
          url = pin.url or "https://github.com/${pin.owner}/${pin.repo}/archive/${pin.rev}.tar.gz";
          sha256 = pin.narHash;
        };
      };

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
      tree = fetch node.locked;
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
    builtins.mapAttrs (_: fetch) pins.sources
    // builtins.mapAttrs (_: pin: flake (fetch pin)) pins.flakes;

  pool =
    inputs
    // {
      charon = null;
      flake-compat = null;
      nix-github-actions = null;
      pre-commit = null;
    };

  inherit (inputs.nixpkgs) lib;
  opt = type: default: lib.mkOption {inherit type default;};

  halfsong = import ./halfsong;
  workshop = import ./packages halfsong;

  build = {
    nixos = import ./hull {inherit lib;};
    darwin = inputs.nix-darwin.lib.darwinSystem;
  };

  modules = dir:
    map (name: dir + "/${name}")
    (lib.filter (lib.hasSuffix ".nix") (lib.attrNames (builtins.readDir dir)));

  hosts = lib.filterAttrs (_: host: host ? class) (import ./hosts.nix);
  system = extra: name: host:
    build.${host.class} {
      specialArgs = {inherit inputs opt;};
      modules =
        modules ./all
        ++ modules ./${name}
        ++ [
          inputs.sops-nix."${host.class}Modules".sops
          {nixpkgs.overlays = import ./overlays inputs;}
        ]
        ++ extra;
    };

  next = system [./vm {environment.etc.switched.text = "yes";}] "orion" hosts.orion;
in
  lib.mapAttrs (system []) hosts
  // {
    inherit halfsong workshop;
    vm = system [./vm {vm.next = next.config.system.build.toplevel;}] "orion" hosts.orion;
  }
