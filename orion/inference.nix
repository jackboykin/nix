{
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

  address = "127.0.0.1:9931";
in {
  environment = {
    systemPackages = [pkgs.rustingstrata];
    sessionVariables.LLAMA_BASE_URL = "http://${address}";
  };

  systemd.services.inference = {
    environment = {
      XDG_CACHE_HOME = "/var/cache/inference";
      XDG_DATA_HOME = "/var/cache/inference";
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
        "--mtp=2"
        "--threads=4"
        "--alias=${lib.removeSuffix "-00001-of-00002.gguf" trunk.name}"
        "--addr=${address}"
        "--ctx=131072"
        "--kv=q8"
        "--temp=1.0"
        "--top-k=20"
        "--top-p=0.95"
        "--auto-unload=900"
        "--no-webui"
      ];
      CacheDirectory = "inference";
      CPUAffinity = "8-11 24-27";
    };
  };
}
