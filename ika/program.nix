# ika itself: one call of rustc, for one crate that needs no other. What comes of it is one file, to be run on the machine
# whose workshop this is
workshop: {test ? false}: let
  inherit (workshop) packages;
  source = builtins.path {
    name = "ika-source";
    path = ./.;
    filter = file: _: builtins.match ".*[.]rs" file != null;
  };
  out = placeholder "out";
  words =
    ["--edition" "2024" "-D" "warnings" "--remap-path-prefix=${source}=ika" "${source}/ika.rs" "-o" out]
    ++ (
      if test
      then ["--test"]
      else ["-C" "opt-level=2" "-C" "codegen-units=1" "-C" "panic=abort" "-C" "strip=symbols"]
    );
in
  if workshop ? clt
  then
    derivation {
      name = "ika";
      system = "aarch64-darwin";
      builder = "${packages.rust}/bin/rustc";
      # the linker makes its id of where it will be, too, unless it is told a name; and it holds on to no Rust for what a panic says
      args = ["-C" "linker=${workshop.clt}/usr/bin/clang" "-C" "link-arg=-Wl,-final_output,ika" "--remap-path-prefix=${packages.rust}=rust"] ++ words;
      SDKROOT = workshop.sdk;
      MACOSX_DEPLOYMENT_TARGET = "27.0";
    }
  else workshop.roomWith ([packages.rust] ++ workshop.base) "ika" (["/usr/bin/rustc" "-C" "linker=/usr/bin/clang"] ++ words)
