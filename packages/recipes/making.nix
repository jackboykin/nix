# For programs in Rust, and for the kernel
{
  p, # NAME, and what is special about it: a package
  shipped,
  source,
  sources,
  libclang,
  ...
}: self:
with self; {
  rust = shipped "rust-${sources.rustc.version}" (map (d: "=${d}") ["${source "rustc"}/rustc" "${source "rust-std"}/rust-std-x86_64-unknown-linux-gnu" "${source "cargo"}/cargo" "${source "rust-src"}/rust-src"]);
  cargo-c = shipped "cargo-c-${sources.cargo-c.version}" ["bin=${source "cargo-c"}"];
  cmake = shipped "cmake-${sources.cmake.version}" ["bin=${source "cmake"}/bin" "share=${source "cmake"}/share"];
  bindgen = p "bindgen" {
    how = "cargo";
    crate = "bindgen-cli";
    uses = [libclang];
  };
  bc = p "bc" {tools = [flex bison]; before = "sed -i '/^SUBDIRS/s/ doc//' Makefile.in";}; # its manual wants a makeinfo
  cpio = p "cpio" {c = "-std=gnu17"; after = "rm /build/out/usr/lib/rmt";}; # tar has that
  tar = p "tar" {};
  xz = p "xz" {};
  elfutils = p "elfutils" {
    uses = [bzip2 curl json-c xz zstd];
    tools = [m4 pkgconf flex bison];
    flags = ["--disable-debuginfod" "--enable-libdebuginfod" "--disable-nls" "--program-prefix=eu-"];
    after = "rm -rf /build/out/etc";
    c = "-Wno-error";
  };
  libbpf = p "libbpf" {
    uses = [elfutils];
    tools = [pkgconf];
    build = "make -C src -j$NIX_BUILD_CORES install PREFIX=/usr LIBDIR=/usr/lib DESTDIR=/build/out";
  };
  pahole = p "pahole" {
    how = "cmake";
    uses = [libbpf];
    flags = ["-DLIBBPF_EMBEDDED=OFF"];
    before = "patch -p1 <${../patches/pahole.patch}"; # drop once 1.33 is out
  };
  zram-generator = p "zram-generator" {
    how = "cargo";
    lock = ../patches/zram-generator.lock;
    uses = [systemd];
    environment.SYSTEMD_UTIL_DIR = "/usr/lib/systemd";
    after = ''
      to=/build/out/usr/lib/systemd
      mkdir -p $to/system-generators $to/system
      mv /build/out/usr/bin/zram-generator $to/system-generators/
      sed 's|@SYSTEMD_SYSTEM_GENERATOR_DIR@|/usr/lib/systemd/system-generators|' units/systemd-zram-setup@.service.in >$to/system/systemd-zram-setup@.service
    '';
  };
}
