# What is built here: every group in recipes/, and where each package comes from in sources/
{
  package,
  shipped,
  libclang,
  sources,
  llvm-tools,
  compilers,
  file,
  vendored,
  more ? _: _: {}, # what stands on other ground, and is different there
  takes ? true, # in a room there is only what a recipe names, so all of it may be taken
  ...
}: let
  inherit (builtins) attrNames readDir;
  all = dir: read: builtins.foldl' (a: b: a // b) {} (map (f: read (dir + "/${f}")) (attrNames (readDir dir)));
  source = name: import ./pin.nix sources.${name};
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
  # with Meson, which takes along what is there, if takes
  lean = name: more: p name (more // {how = "meson"; flags = (if takes then [] else ["-Dauto_features=disabled"]) ++ (more.flags or []);});
  # with CMake, as a library one links to
  shared = name: more: p name (more // {how = "cmake"; flags = ["-DBUILD_SHARED_LIBS=ON" "-DBUILD_TESTING=OFF"] ++ (more.flags or []);});
  cargo = name: more: p name (more // {how = "cargo";});
  # what is only Python goes where Python looks, in $site: FROM, which its makers ship
  pure = name: from: more: p name (more
    // {
      uses = [self.python] ++ (more.uses or []);
      build = "site=/build/out/usr/lib/python-release/lib/python3.15/site-packages; mkdir -p $site /build/out/usr/bin; cp -r ${from} $site/";
    });
  # for those who ship no configure
  auto = with self; [autoconf automake libtool m4 perl pkgconf];
  given = {inherit p lean shared cargo pure auto plain shipped source sources libclang llvm-tools compilers file vendored;};
  self = all ./recipes (f: import f given self) // more given self;
in
  self
