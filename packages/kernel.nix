# A kernel, with its image and its modules where one looks for them: /usr/lib/modules/VERSION
{
  package,
  packages,
  libclang,
  pin,
}: let
  tools = with packages; [make bash coreutils perl python flex bison bc cpio tar xz zstd kmod openssl elfutils pahole rust bindgen];
  told = {
    KBUILD_BUILD_USER = "chain";
    KBUILD_BUILD_HOST = "chain";
    CLANG_NO_DEFAULT_CONFIG = "1"; # it knows by itself what each of its parts can bear
    KBUILD_BUILD_VERSION = "1";
    KBUILD_BUILD_TIMESTAMP = "Tue Jan  1 00:00:00 UTC 1980";
  };
  # what depmod says is about all modules, so it comes from whoever has all of them. It
  # `uses` those, and so stands for the whole kernel
  known = kernel: modules:
    package {
      name = "linux-modules";
      inherit (kernel) version;
      uses = [kernel] ++ modules;
      tools = with packages; [kmod coreutils];
      build = ''
        mkdir -p all/lib
        cp -rs /usr/lib/modules all/lib/
        v=$(ls all/lib/modules)
        chmod -R u+w all
        depmod -b all $v
        grep -q : all/lib/modules/$v/modules.dep
        mkdir -p /build/out/usr/lib/modules/$v
        for f in all/lib/modules/$v/modules.*; do [ -L $f ] || cp $f /build/out/usr/lib/modules/$v/; done
      '';
    }
    // {inherit kernel;};
in
  {
    config, # what is chosen; the rest is as the kernel has it
    patches ? [],
    modules ? _: [], # others' modules, of those there are at the end
  }: let
    kernel = package {
      name = "linux";
      inherit (pin) version;
      source = import ./pin.nix pin;
      inherit tools;
      before = builtins.concatStringsSep "\n" (map (p: "patch -p1 <${p}") patches);
      # `build` is what modules are built against. Nobody needs that to run
      build = ''
        make="make LLVM=1 -j$NIX_BUILD_CORES"
        cp ${config} .config
        $make olddefconfig
        if grep '^CONFIG_' ${config} | grep -Fvxf .config; then echo "these are not to be had"; exit 1; fi
        $make bzImage modules
        $make INSTALL_MOD_PATH=/build/out/usr INSTALL_MOD_STRIP=1 modules_install
        at=/build/out/usr/lib/modules/$(make -s kernelrelease)
        cp arch/x86/boot/bzImage $at/vmlinuz
        rm -f $at/build $at/source
        for f in $at/modules.*; do case $f in *.builtin | *.builtin.modinfo | *.builtin.ranges | *.order) ;; *) rm $f ;; esac; done

        $make run-command KBUILD_RUN_COMMAND="scripts/package/install-extmod-build $build"
        cp .config $build/
        find rust -type f ! -name '*.o' ! -name '*.cmd' | cpio -pdm $build
        llvm-strip --strip-debug -o $build/vmlinux vmlinux # its types, which those of a module add to
      '';
      environment = told // {outputs = ["out" "build"];};
    };
    # SOURCE holds a module, in the directory AT
    module = {at ? ".", ...} @ given:
      package (removeAttrs given ["at"]
        // {
          tools = tools ++ [libclang];
          build = ''
            make="make -C ${kernel.build} LLVM=1 -j$NIX_BUILD_CORES M=$PWD/${at}"
            $make modules
            $make INSTALL_MOD_PATH=/build/out/usr INSTALL_MOD_STRIP=1 modules_install
            find /build/out/usr -name 'modules.*' -exec rm {} +
          '';
          environment = told;
        });
  in
    known kernel (modules {
      inherit module;
      bcachefs = module {
        name = "bcachefs-module";
        inherit (packages.bcachefs) version;
        source = packages.bcachefs.module;
      };
      stel = source:
        module {
          name = "stel-module";
          version = "0";
          inherit source;
          at = "hosts/linux";
        };
    })
