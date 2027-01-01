# From the firmware to the first program: the disk, the initrd and the boot loader
{
  p, # NAME, and what is special about it: a package
  pure,
  source,
  sources,
  libclang,
  ...
}: self:
with self; {
  # ---- a disk that is locked

  json-c = p "json-c" {how = "cmake"; flags = ["-DBUILD_STATIC_LIBS=OFF" "-DBUILD_TESTING=OFF" "-DBUILD_APPS=OFF" "-DCMAKE_POLICY_VERSION_MINIMUM=3.5"];};
  popt = p "popt" {flags = ["--disable-nls"];};
  # device-mapper wants it, and systemd wants device-mapper: so it is made once more, alone
  libudev = p "systemd" {
    how = "meson";
    tools = [gperf jinja2 bash coreutils util-linux libxcrypt libcap];
    build = ''
      meson setup /build/made --prefix=/usr --libdir=lib -Dauto_features=disabled -Dmode=release -Dtests=false -Dversion-tag=${sources.systemd.version}
      lib=$(ninja -C /build/made -t targets all | grep -o '^libudev\.so\.[0-9]*\.[0-9.]*[0-9]:' | tr -d : | head -n1)
      ninja -C /build/made -j$NIX_BUILD_CORES $lib src/libudev/libudev.pc
      mkdir -p /build/out/usr/lib/pkgconfig
      cp -d /build/made/libudev.so /build/made/libudev.so.1 /build/made/$lib /build/out/usr/lib/
      cp /build/made/src/libudev/libudev.pc /build/out/usr/lib/pkgconfig/
      install -D src/libudev/libudev.h /build/out/usr/include/libudev.h
    '';
  };
  device-mapper = p "lvm2" {
    tools = [libudev pkgconf bash];
    build = ''
      ./configure --prefix=/usr --libdir=/usr/lib --sbindir=/usr/bin --with-usrlibdir=/usr/lib --with-udevdir=/usr/lib/udev/rules.d --enable-pkgconfig --enable-udev_rules --enable-udev_sync --disable-readline --disable-selinux --with-user= --with-group=
      make -j$NIX_BUILD_CORES device-mapper
      make install_device-mapper DESTDIR=/build/out
      chmod -R u+w /build/out
      rm -rf /build/out/usr/share/man
    '';
  };
  cryptsetup = p "cryptsetup" {
    uses = [device-mapper popt json-c openssl util-linux];
    tools = [pkgconf bash];
    flags = ["--with-crypto_backend=openssl" "--disable-ssh-token" "--disable-asciidoc" "--disable-nls" "--disable-static" "--with-tmpfilesdir=/usr/lib/tmpfiles.d"];
  };
  tpm2-tss = p "tpm2-tss" {
    uses = [openssl];
    tools = [pkgconf perl bash];
    # systemd talks to the chip with esys, and to it alone
    flags = ["--disable-fapi" "--disable-policy" "--disable-doxygen-doc" "--disable-tcti-spidev" "--with-udevrulesdir=/usr/lib/udev/rules.d" "--with-udevrulesprefix=60-" "--with-sysusersdir=/usr/lib/sysusers.d" "--with-tmpfilesdir=/usr/lib/tmpfiles.d" "--disable-weakcrypto"];
    after = "rm -rf /build/out/usr/share/man /build/out/etc /build/out/var";
  };

  # ---- the boot loader, and what puts a kernel, its initrd and its command line into one file

  pyelftools = pure "pyelftools" "elftools" {};
  pefile = pure "pefile" "pefile.py ordlookup" {};

  # ---- bcachefs

  lz4 = p "lz4" {how = "make"; flags = ["PREFIX=/usr" "BUILD_STATIC=no"]; after = "rm -rf /build/out/usr/share/man";};
  liburcu = p "liburcu" {};
  # `module` is what the kernel's part is built from, with the crates it takes
  bcachefs = p "bcachefs" {
    how = "cargo";
    uses = [liburcu lz4 zstd util-linux];
    tools = [libclang systemd bindgen];
    before = "patch -p1 <${../patches/bcachefs-lookup-errors.patch}";
    git = {
      bitvec = "${source "crate-bitvec"}/bitvec";
      funty = "${source "crate-funty"}/funty";
      fuser = source "crate-fuser";
      g2p = "${source "crate-g2p"}/g2p";
      g2poly = "${source "crate-g2p"}/g2poly";
      g2gen = "${source "crate-g2p"}/g2gen";
      g2p-kernels = "${source "crate-g2p"}/g2p-kernels";
      nestify = source "crate-nestify";
      pin-init = source "crate-pin-init";
      pin-init-internal = "${source "crate-pin-init"}/internal";
      walkdir = source "crate-walkdir";
    };
    environment = {
      BCACHEFS_VERSION = "v${sources.bcachefs.version}";
      SYSTEMD_ASK_PASSWORD = "/usr/bin/systemd-ask-password";
      RUSTFLAGS = "-C default-linker-libraries -C llvm-args=-hot-cold-split=true";
      outputs = ["out" "module"];
    };
    after = ''
      cd /build/out/usr
      for n in mkfs fsck mount; do ln -s bcachefs bin/$n.bcachefs; done
      mkdir -p lib/systemd/system-generators lib/systemd/system lib/udev/rules.d
      ln -s ../../../bin/bcachefs lib/systemd/system-generators/bcachefs-mount-generator
      sed 's|@ROOT_SBINDIR@|/usr/bin|' /build/work/bcachefs-wait-devices@.service.in >lib/systemd/system/bcachefs-wait-devices@.service
      sed 's|@ROOT_SBINDIR@|/usr/bin|' /build/work/udev/64-bcachefs.rules.in >lib/udev/rules.d/64-bcachefs.rules

      # as its dkms/install.rs lays it out
      cd /build/work
      to=$module/src/fs
      mkdir -p $to/os/linux_user
      cp dkms/Makefile $module/
      echo "BCACHEFS_VERSION := $BCACHEFS_VERSION" >$module/build.vars
      cp -r fs $to/bcachefs
      cp -r errno futex vstructs sum_refinements Cargo.lock $to/
      cp -r os/* $to/os/
      mv /build/vendor $to/cargo-vendor
      sed '/^\[source.here\]/,/^directory/d; s/"here"/"vendored-sources"/' /build/.cargo/config.toml >$to/cargo-vendor.toml
      {
        printf '[workspace]\nresolver = "2"\nmembers = ["bcachefs", "os/linux_kernel/bindgen"]\n'
        sed -n '/^\[workspace.dependencies\]/,/^\[package\]/p; /^\[profile.release\]/,/^\[package.metadata/p; /^\[patch.crates-io\]/,$p' Cargo.toml | grep -v '^\[package'
      } >$to/Cargo.toml
      # and the lock file loses what only the program took
      cargo metadata --offline --format-version 1 --manifest-path $to/Cargo.toml --config $to/cargo-vendor.toml --config "source.vendored-sources.directory='$to/cargo-vendor'" >/dev/null
    '';
  };

  # ---- what the hardware is given to run

  linux-firmware = p "linux-firmware" {
    tools = [zstd coreutils];
    build = ''
      to=/build/out/usr/lib/firmware
      for d in amdgpu rtl_nic; do
        mkdir -p $to/$d
        for f in $d/*; do echo $f; done | xargs -P $NIX_BUILD_CORES -I{} zstd -q -19 {} -o $to/{}.zst
      done
      sed -n 's/^Link: \(amdgpu\|rtl_nic\)\(.*\) -> \(.*\)/\1\2 \3/p' WHENCE | while read -r name what; do ln -s $what.zst $to/$name.zst; done
    '';
  };
  # the processor's, as the kernel finds it in front of an initrd
  microcode = p "linux-firmware" {
    tools = [cpio];
    build = ''
      mkdir -p kernel/x86/microcode /build/out/usr/lib/firmware
      cat amd-ucode/microcode_*.bin >kernel/x86/microcode/AuthenticAMD.bin
      find kernel -exec touch -hd @1 {} +
      find kernel | sort | cpio -o -H newc -R 0:0 --reproducible >/build/out/usr/lib/firmware/amd-ucode.img
    '';
  };
}
