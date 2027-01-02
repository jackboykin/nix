# What is another thing on the Mac, or only there
{
  p, # NAME, and what is special about it: a package
  plain,
  shipped,
  source,
  sources,
  file,
  ...
}: self:
with self; let
  # what nixpkgs has finished for the Mac is that, whatever the recipe of this name says
  borrowed = builtins.mapAttrs (name: _:
    p name {
      source = null;
      build = "mkdir -p /build/out/usr/bin; ln -s ${source name}/bin/* /build/out/usr/bin/";
    }) (builtins.listToAttrs (builtins.filter (pin: pin.value.type or "" == "nixpkgs") (map (name: {inherit name; value = sources.${name};}) (builtins.attrNames sources))));
in
borrowed // {
  # here Rust looks beside itself for everything, so it is all in one place
  rust = shipped "rust-${sources.rustc.version}" (map (from: "=${from}") [
    "${source "rustc"}/rustc" "${source "rust-std"}/rust-std-aarch64-apple-darwin" "${source "cargo"}/cargo" "${source "rust-src"}/rust-src"
    "${source "clippy"}/clippy-preview" "${source "rustfmt"}/rustfmt-preview" "${source "rust-analyzer"}/rust-analyzer-preview"
  ] ++ ["lib=${source "rust-std-wasm"}/rust-std-wasm32-wasip2/lib"]);
  rust-more = rust;
  rust-wasm = rust;
  cmake = shipped "cmake-${sources.cmake.version}" ["=${source "cmake"}/CMake.app/Contents"];

  python-release = p "python-release" {
    build = ''
      llvm-strip() { :; }
      rm -r bin/idle* bin/pip* lib/python3*/site-packages/pip* lib/libtcl* lib/tcl* lib/tk* lib/itcl* lib/thread* lib/python3*/lib-dynload/_tkinter* lib/python3*/tkinter lib/python3*/idlelib lib/python3*/turtle*
      cp -R . /build/out/usr/
    '';
  };
  splash = p "splash" {
    build = ''
      llvm-strip() { :; }
      mkdir -p /build/out/usr/bin /build/out/usr/lib; cp -R . /build/out/usr/lib/splash
      printf '#!/bin/sh\nexport PYTHONDONTWRITEBYTECODE=1\nexec %s -s -u %s "$@"\n' /usr/lib/splash/python/bin/python3 /usr/lib/splash/install/launcher.py >/build/out/usr/bin/splash
      chmod 755 /build/out/usr/bin/splash
      install -Dm644 install/completions/_splash /build/out/usr/share/zsh/site-functions/_splash
    '';
  };

  # Vulkan is made of Metal, by one library. There is no choice of drivers, so nobody is needed to make it
  vulkan-loader = p "moltenvk" {
    tools = [vulkan-headers];
    build = ''
      to=/build/out/usr/lib; mkdir -p $to/pkgconfig
      cp $(find . -path '*dylib/macOS/libMoltenVK.dylib') $to/; for n in libvulkan.1 libvulkan; do ln -s libMoltenVK.dylib $to/$n.dylib; done
      printf 'Name: Vulkan-Loader\nDescription: MoltenVK\nVersion: 1.4.363\nLibs: -L%s -lMoltenVK\nCflags: -I${vulkan-headers}/include\n' /usr/lib >$to/pkgconfig/vulkan.pc
    '';
  };

  # where Apple's tools are. Apple's own xcrun takes them from nowhere but Apple's places
  xcrun = plain "xcrun" {} ''
    mkdir -p $out/bin; cat >$out/bin/xcrun <<'END'
    #!/bin/sh
    while [ $# -gt 0 ]; do
      case $1 in
        -sdk | --sdk) shift ;;
        -show-sdk-path | --show-sdk-path) exec echo "$SDKROOT" ;;
        -show-sdk-version | --show-sdk-version) exec echo ${sources.clt-sdk.version} ;;
        -f | -find | --find) command -v "$2"; exit ;;
        *) exec "$@" ;;
      esac
      shift
    done
    END
    chmod +x $out/bin/xcrun
  ''
  // {uses = [];};
  # for what only the App Store has
  mas = p "mas" {
    source = null;
    build = ''
      llvm-strip() { :; }
      pkgutil --expand-full ${file sources.mas.url sources.mas.hash} /build/x
      mkdir -p /build/out/usr/bin; cp /build/x/mas.pkg/Payload/*/local/opt/mas/libexec/bin/mas /build/out/usr/bin/
    '';
  };

  aspell-en = aspell;
}
