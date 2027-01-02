# The rest: what a terminal and films need, and small things. kwi itself is among KDE's, in ../kde.json
{
  p, # NAME, and what is special about it: a package
  lean,
  pure,
  cargo,
  source,
  sources,
  shipped,
  libclang,
  ...
}: self:
with self; {
  # ---- a terminal

  libghostty-vt = p "libghostty-vt" {
    tools = [zig];
    build = ''
      DESTDIR=/build/out ZIG_GLOBAL_CACHE_DIR=/build/zig zig build -j$NIX_BUILD_CORES --prefix /usr --system ${source "libghostty-vt-deps"} -Dtarget=x86_64-linux-gnu -Dcpu=baseline -Doptimize=ReleaseFast -Dstrip=true
      rm /build/out/usr/lib/pkgconfig/libghostty-vt-static.pc
    '';
  };

  # ---- films

  luajit = p "luajit" {how = "make"; flags = ["PREFIX=/usr" "DEFAULT_CC=clang"];};
  uchardet = p "uchardet" {how = "cmake"; flags = ["-DBUILD_STATIC=OFF" "-DBUILD_BINARY=OFF" "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"];};
  # without the menus that are written in Java
  libbluray = lean "libbluray" {uses = [fontconfig freetype libxml2]; flags = ["-Denable_tools=false" "-Dfontconfig=enabled" "-Dfreetype=enabled" "-Dlibxml2=enabled"];};
  docutils = pure "docutils" "docutils" {
    after = ''
      printf '%s\n' '#!/usr/bin/python3' 'from docutils.core import rst2man' 'rst2man()' >/build/out/usr/bin/rst2man
      chmod 755 /build/out/usr/bin/rst2man
    '';
  };
  mpv = lean "mpv" {
    tuned = true;
    uses = [alsa-lib curl ffmpeg lcms2 libarchive libass libdrm libglvnd libjpeg-turbo libplacebo libpulse libva libxkbcommon luajit mesa pipewire uchardet vulkan-loader wayland zimg];
    tools = [docutils python vulkan-headers wayland-protocols];
    flags = ["-Db_lto=true" "-Db_lto_mode=thin" "-Dbuild-date=false" "-Dlua=luajit"]
      ++ map (o: "-D${o}=enabled") ["cplugins" "dmabuf-wayland" "iconv" "jpeg" "lcms2" "libarchive" "libavdevice" "libcurl" "manpage-build" "pipewire" "uchardet" "vaapi" "vaapi-wayland" "vector" "vulkan" "wayland" "zimg" "zlib"];
  };
  # mpv loads what ~/.config/mpv/scripts has, so that is where a link to each of these goes
  mpv-mpris = p "mpv-mpris" {uses = [ffmpeg glib mpv]; tools = [pkgconf wayland-protocols]; build = "make mpris.so; install -D mpris.so /build/out/usr/lib/mpv-mpris/mpris.so";};
  uosc = p "uosc" {
    uses = [mpv];
    build = ''
      to=/build/out/usr/share
      mkdir -p $to/mpv/scripts $to/fonts/uosc
      cp -r scripts/uosc $to/mpv/scripts/
      rm $to/mpv/scripts/uosc/bin/ziggy-darwin $to/mpv/scripts/uosc/bin/ziggy-windows.exe
      chmod 755 $to/mpv/scripts/uosc/bin/ziggy-linux
      cp fonts/* $to/fonts/uosc/
    '';
  };

  # ---- Nix, as an editor sees it

  nib = cargo "nib" {
    uses = [shellcheck];
    crate = "crates/nib";
    git.nixon = "${source "nixon"}/crates/nixon";
    environment.NIB_SHELLCHECK_FALLBACK = "/usr/bin/shellcheck";
  };
  rust-wasm = shipped "rust-wasm-${sources.rust-std-wasm.version}" ["lib=${source "rust-std-wasm"}/rust-std-wasm32-wasip2/lib"];
  # what Zed calls an extension
  nib-zed = cargo "nib" {
    name = "nib-zed";
    lock = "${source "nib"}/editors/zed/Cargo.lock";
    tools = [rust-wasm];
    build = ''
      cd editors/zed
      cargo build --frozen --release --target wasm32-wasip2 -j$NIX_BUILD_CORES
      to=/build/out/usr/lib/nib-zed
      install -Dm644 target/wasm32-wasip2/release/nib_zed.wasm $to/extension.wasm
      { cat extension.toml; printf '\n[lib]\nkind = "Rust"\n'; } >$to/extension.toml
    '';
  };

  # ---- the system

  # the one scheduler of many. Its part for the kernel is compiled by clang, and libbpf comes with the crates
  scx_cosmos = cargo "scx_cosmos" {crate = "scheds/rust/scx_cosmos"; uses = [elfutils]; tools = [libclang];};
  dosfstools = p "dosfstools" {flags = ["--enable-compat-symlinks"];}; # mkfs.vfat and fsck.vfat
  hostname = p "hostname" {how = "make";};
}
