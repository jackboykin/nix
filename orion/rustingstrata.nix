{
  inference,
  lib,
  pkgs,
  ...
}: let
  trunk = inference.gguf "UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf" "9ac1d6d207656af457571f7acd06896f0af1a71c40cd14ea1c99d2c1d2bd1832";
  engram = inference.gguf "engram/Qwen4-35B-A3B-engram-Q8_0.gguf_file" "0d6fdae2bf06db3dc0275cc307f147b2b4f74d0c1406f22713a6ee45ce4e31ec";
in {
  environment.systemPackages = [pkgs.rustingstrata];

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
        "--alias=${inference.name}"
        "--addr=127.0.0.1:${toString inference.port}"
        "--ctx=${toString inference.context}"
        "--kv=q8"
        "--temp=1.0"
        "--top-k=20"
        "--top-p=0.95"
        "--auto-unload=${toString inference.idle}"
        "--no-webui"
      ];
      CacheDirectory = "inference";
      CPUAffinity = "8-11 24-27";
    };
  };
}
