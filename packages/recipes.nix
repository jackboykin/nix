# What is built here: every group in recipes/, and where each package comes from in sources/
{
  package,
  shipped,
  libclang,
  linux,
  llvm-tools,
  compilers,
  file,
  crates,
  vendored,
  ...
}: let
  inherit (builtins) attrNames fromJSON mapAttrs readDir readFile;
  all = dir: read: builtins.foldl' (a: b: a // b) {} (map (f: read (dir + "/${f}")) (attrNames (readDir dir)));
  sources = all ./sources (f: fromJSON (readFile f));
  source = name: let
    s = sources.${name};
  in
    # fetchTree reads all of it each time, and for a tarball opens Nix's cache of them, which takes longer than all the rest
    if s ? rev # for those whose tarballs are hard to come by
    then held s.hash {type = "git"; shallow = true; inherit (s) url rev;}
    else if s ? type
    then held s.hash {inherit (s) type url;}
    else fetchTarball {inherit (s) url; sha256 = s.hash;};
  # what fetchTarball does by itself: if the store has what has this hash, that is it. Nobody builds the derivation, it only knows the path
  held = narHash: what: let
    path = builtins.unsafeDiscardStringContext (derivation {name = "source"; system = "builtin"; builder = "none"; outputHashMode = "recursive"; outputHash = narHash;}).outPath;
  in
    if builtins.pathExists path
    then builtins.appendContext path {${path}.path = true;}
    else fetchTree (what // {inherit narHash;});
  make' = name: more: package ({inherit name; inherit (sources.${name}) version; source = source name;} // more);
  # make can be built without a make
  plain = make' "make" {
    build = ''
      ./configure --prefix=/usr --disable-nls --without-guile --disable-dependency-tracking
      sh build.sh
      ./make install DESTDIR=/build/out
    '';
  };
  # what each way of building asks for
  with' = {
    meson = [self.meson self.pkgconf];
    cmake = [self.cmake self.ninja self.pkgconf];
    cargo = [self.rust self.pkgconf];
  };
  p = name: more: make' name (more // {tools = [plain] ++ (with'.${more.how or ""} or []) ++ (more.tools or []);});
  # with Meson, and nothing is taken along just because it is there
  lean = name: more: p name (more // {how = "meson"; flags = ["-Dauto_features=disabled"] ++ (more.flags or []);});
  # with CMake, as a library one links to
  shared = name: more: p name (more // {how = "cmake"; flags = ["-DBUILD_SHARED_LIBS=ON" "-DBUILD_TESTING=OFF"] ++ (more.flags or []);});
  cargo = name: more: p name (more // {how = "cargo";});
  # what is only Python goes where Python looks: FROM, which its makers ship
  pure = name: from: uses: p name {
    uses = [self.python] ++ uses;
    build = "mkdir -p /build/out/usr/lib/python3.14/site-packages; cp -r ${from} /build/out/usr/lib/python3.14/site-packages/";
  };
  # for those who ship no configure
  auto = with self; [autoconf automake libtool m4 perl pkgconf];
  self = all ./recipes (f: import f {inherit p lean shared cargo pure auto plain shipped source sources libclang linux llvm-tools compilers file crates vendored;} self);
in
  self
