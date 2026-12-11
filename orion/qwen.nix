{
  config,
  lib,
  pkgs,
  ...
}: let
  rev = "3260a77d6f04ad2a5b227b1915b6a1d148140fad";
  fetch = file: sha256:
    pkgs.fetchurl {
      url = "https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/${rev}/${file}";
      inherit sha256;
    };

  trunk = fetch "UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf" "9ac1d6d207656af457571f7acd06896f0af1a71c40cd14ea1c99d2c1d2bd1832";
  engram = fetch "engram/Qwen4-35B-A3B-engram-Q8_0.gguf_file" "0d6fdae2bf06db3dc0275cc307f147b2b4f74d0c1406f22713a6ee45ce4e31ec";
  mtp = fetch "MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf" "09ee7bbed8eb6e8108c4d5eadbfb34f24e899a74ebae65a6675e7b0d660d7cf6";

  address = "127.0.0.1:9931";
  render = "dev-dri-by\\x2dpath-pci\\x2d${config.hardware.stel-session.address}\\x2drender.device";
in {
  environment = {
    systemPackages = [pkgs.rustingstrata];
    sessionVariables.LLAMA_BASE_URL = "http://${address}";
  };

  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="renderD*", TAG+="systemd"
  '';

  systemd.services.rustingstrata = {
    wantedBy = [render];
    bindsTo = [render];
    after = [render];
    unitConfig.ConditionPathExists = "/sys/bus/pci/drivers/amdgpu/${config.hardware.stel-session.address}";
    environment = {
      XDG_CACHE_HOME = "/var/cache/rustingstrata";
      XDG_DATA_HOME = "/var/cache/rustingstrata";
      STRATA_NO_UPDATE_CHECK = "1";
      STRATA_VK_PRIORITY = "low";
    };
    serviceConfig = {
      ExecStart = lib.escapeShellArgs [
        (lib.getExe pkgs.rustingstrata)
        "serve"
        "--gpu"
        "--model=${trunk}"
        "--ple=${engram}"
        "--mtp-model=${mtp}"
        "--mtp=2"
        "--threads=4"
        "--alias=qwen4"
        "--addr=${address}"
        "--ctx=131072"
        "--kv=q8"
        "--temp=0.6"
        "--top-k=20"
        "--top-p=0.95"
        "--auto-unload=900"
        "--no-webui"
      ];
      CacheDirectory = "rustingstrata";
      CPUAffinity = "8-11 24-27";
    };
  };
}
