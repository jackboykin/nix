# Where a pin's source is. A pin is {version; url; hash;}, and of these what it takes:
#   type = "file"   not an archive
#   type = "nixpkgs", path   what they have built, by its place in the store
#   flat            the hash of the file itself, which is fetched when something is built from it
#   rev             a commit, when it comes by git
#   branch, line    what it stays on. For nixpkgs, which of their jobs
#   signer          who has to sign what comes next. $version is the one that comes
#   of              the program whose lock file decides
#   flake, held     what default.nix calls; what ika leaves alone unless it is named
pin: let
  path = builtins.unsafeDiscardStringContext (derivation {name = "source"; system = "builtin"; builder = "none"; outputHashMode = "recursive"; outputHash = pin.hash;}).outPath;
  # if the store has what has this hash, that is it, as fetchTarball does by itself. Nobody builds the derivation, it only
  # knows the path. fetchTree would read all of it each time
  held = what:
    if builtins.pathExists path
    then builtins.appendContext path {${path}.path = true;}
    else (fetchTree (what // {inherit (pin) url; narHash = pin.hash;})).outPath;
in
  if pin ? rev
  then held {type = "git"; shallow = true; inherit (pin) rev;}
  else if pin.type or "" == "nixpkgs"
  then builtins.storePath pin.path
  else if pin ? type
  then held {inherit (pin) type;}
  else fetchTarball {inherit (pin) url; sha256 = pin.hash;}
