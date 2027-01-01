# The rest: what a terminal and films need, and small things. kwi itself is among KDE's, in ../kde.json
{
  p, # NAME, and what is special about it: a package
  lean,
  cargo,
  source,
  sources,
  shipped,
  libclang,
  ...
}: self:
with self; let
  inherit (builtins) attrValues concatStringsSep mapAttrs;
in {
  # ---- a terminal

  libghostty-vt = p "libghostty-vt" {
    tools = [zig];
    build = ''
      DESTDIR=/build/out ZIG_GLOBAL_CACHE_DIR=/build/zig zig build -j$NIX_BUILD_CORES --prefix /usr --system ${source "libghostty-vt-deps"} -Dtarget=x86_64-linux-gnu -Dcpu=baseline -Doptimize=ReleaseFast -Dstrip=true
      rm /build/out/usr/lib/libghostty-vt.a /build/out/usr/lib/pkgconfig/libghostty-vt-static.pc
    '';
  };

  # ---- films

  luajit = p "luajit" {how = "make"; flags = ["PREFIX=/usr" "DEFAULT_CC=clang"]; after = "rm /build/out/usr/lib/*.a";};
  uchardet = p "uchardet" {how = "cmake"; flags = ["-DBUILD_STATIC=OFF" "-DBUILD_BINARY=OFF" "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"];};
  # without the menus that are written in Java
  libbluray = lean "libbluray" {uses = [fontconfig freetype libxml2]; flags = ["-Denable_tools=false" "-Dfontconfig=enabled" "-Dfreetype=enabled" "-Dlibxml2=enabled"];};
  docutils = p "docutils" {
    uses = [python];
    build = ''
      mkdir -p /build/out/usr/lib/python3.14/site-packages /build/out/usr/bin
      cp -r docutils /build/out/usr/lib/python3.14/site-packages/
      printf '%s\n' '#!/usr/bin/python3' 'from docutils.core import rst2man' 'rst2man()' >/build/out/usr/bin/rst2man
      chmod 755 /build/out/usr/bin/rst2man
    '';
  };
  mpv = lean "mpv" {
    uses = [curl ffmpeg lcms2 libarchive libass libbluray libjpeg-turbo libplacebo libva libxkbcommon luajit pipewire uchardet vulkan-loader wayland zimg];
    tools = [docutils python vulkan-headers wayland-protocols];
    flags = ["-Db_lto=true" "-Db_lto_mode=thin" "-Dbuild-date=false" "-Dgl=disabled" "-Dlua=luajit"]
      ++ map (o: "-D${o}=enabled") ["cplugins" "dmabuf-wayland" "iconv" "jpeg" "lcms2" "libarchive" "libavdevice" "libbluray" "libcurl" "manpage-build" "pipewire" "uchardet" "vaapi" "vaapi-wayland" "vector" "vulkan" "wayland" "zimg" "zlib"];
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
  sbctl = p "sbctl" {
    uses = [pcsclite util-linux];
    tools = [go pkgconf];
    build = let
      modules = mapAttrs (_: source) {
        "github.com/fatih/color" = "go-color";
        "github.com/foxboron/go-tpm-keyfiles" = "go-tpm-keyfiles";
        "github.com/foxboron/go-uefi" = "go-uefi";
        "github.com/go-piv/piv-go" = "go-piv";
        "github.com/goccy/go-yaml" = "go-yaml";
        "github.com/google/certificate-transparency-go" = "go-certificate-transparency";
        "github.com/google/go-attestation" = "go-attestation";
        "github.com/google/go-tpm" = "go-tpm";
        "github.com/google/go-tspi" = "go-tspi";
        "github.com/google/uuid" = "go-uuid";
        "github.com/landlock-lsm/go-landlock" = "go-landlock";
        "github.com/mattn/go-colorable" = "go-colorable";
        "github.com/mattn/go-isatty" = "go-isatty";
        "github.com/pkg/errors" = "go-errors";
        "github.com/spf13/afero" = "go-afero";
        "github.com/spf13/cobra" = "go-cobra";
        "github.com/spf13/pflag" = "go-pflag";
        "golang.org/x/crypto" = "go-crypto";
        "golang.org/x/exp" = "go-exp";
        "golang.org/x/sys" = "go-sys";
        "golang.org/x/text" = "go-text";
        "golang.org/x/xerrors" = "go-xerrors";
      };
    in ''
      export GO111MODULE=off GOPATH=/build/go
      put() { mkdir -p /build/go/src/$1; cp -r $2/. /build/go/src/$1/; }
      ${concatStringsSep "\n" (attrValues (mapAttrs (to: from: "put ${to} ${from}") modules))}
      put kernel.org/pub/linux/libs/security/libcap/psx ${source "libcap"}/psx
      put github.com/foxboron/sbctl .
      cd /build/go/src/github.com/foxboron/sbctl
      go build -trimpath -ldflags '-s -w -buildid= -X github.com/foxboron/sbctl.Version=${sources.sbctl.version}' -o /build/out/usr/bin/sbctl ./cmd/sbctl
    '';
  };
}
