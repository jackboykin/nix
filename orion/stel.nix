{
  config,
  workshop,
  inputs,
  lib,
  opt,
  pkgs,
  ...
}: let
  address = "0000:03:00.0";
  library = "/usr/lib/libstel_drm.so";
  driver = workshop.package {
    name = "stel-drm";
    version = "0";
    source = inputs.stel;
    tools = with workshop.packages; [make pkgconf rust];
    build = ''
      cargo build --release --frozen -j$NIX_BUILD_CORES --package stel-drm --lib --features unproven
      to=/build/out/usr
      install -D target/release/libstel_drm.so $to/lib/libstel_drm.so
      mkdir -p $to/lib/stel $to/share/vulkan/icd.d
      ln -s ../libstel_drm.so $to/lib/stel/stel_gbm.so
      sh scripts/icd-json.sh ${library} >$to/share/vulkan/icd.d/stel_icd.x86_64.json
    '';
  };
in {
  options.hardware.stel = opt lib.types.bool true;

  config = lib.mkMerge [
    {
      environment.systemPackages = [
        pkgs.mesa
        (pkgs.writeShellScriptBin "gpu" ''
          if [ $# -eq 0 ]; then
            exec basename "$(readlink /sys/bus/pci/devices/${address}/driver || echo none)"
          fi
          exec run0 env PCI_ADDR=${address} ${pkgs.bash}/bin/bash ${inputs.stel}/scripts/card.sh bind "$1"
        '')
      ];
    }
    (lib.mkIf config.hardware.stel {
      services.udev.extraRules = ''
        SUBSYSTEM=="drm", KERNEL=="card*", KERNELS=="${address}", SYMLINK+="dri/stel"
      '';

      environment = {
        systemPackages = [driver];
        etc = {
          "modprobe.d/gpu.conf".text = "blacklist amdgpu\noptions stel host_mib=17408\n";
          drirc.text = ''
            <driconf>
              <device driver="loader" kernel_driver="stel">
                <application name="Default">
                  <option name="dri_driver" value="zink"/>
                </application>
              </device>
            </driconf>
          '';
        };
        sessionVariables = {
          KWIN_DRM_DEVICES = "/dev/dri/stel";
          QSG_RHI_BACKEND = "vulkan";
        };
      };

      systemd.user.services.plasma-kwin_wayland.environment = {
        GBM_BACKENDS_PATH = "/usr/lib/stel";
        __EGL_VENDOR_LIBRARY_FILENAMES = "${pkgs.writeText "stel-egl.json" (builtins.toJSON {
          file_format_version = "1.0.0";
          ICD.library_path = library;
        })}";
      };
    })
  ];
}
