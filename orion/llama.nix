{pkgs, ...}: let
  rev = "3260a77d6f04ad2a5b227b1915b6a1d148140fad";
  split = n: hash: rec {
    name = "Qwen4-35B-A3B-UD-IQ4_XS-0000${n}-of-00002.gguf";
    path = pkgs.fetchurl {
      url = "https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/${rev}/UD-IQ4_XS/${name}";
      sha256 = hash;
    };
  };
  model = pkgs.linkFarm "qwen4-35b-a3b" [
    (split "1" "9ac1d6d207656af457571f7acd06896f0af1a71c40cd14ea1c99d2c1d2bd1832")
    (split "2" "419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4")
  ];
  presets = pkgs.writeText "llama-presets.ini" ''
    version = 1

    [qwen4]
    model = ${model}/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf
    ctx-size = 131072
    cache-type-k = q8_0
    cache-type-v = q8_0
    spec-type = draft-mtp
    spec-draft-n-max = 2
  '';
in {
  services.llama-cpp = {
    enable = true;
    package = pkgs.llama-cpp-vulkan;
    settings = {
      models-preset = "${presets}";
      sleep-idle-seconds = 900;
      cors-origins = "localhost";
    };
  };

  systemd.services.llama-cpp.environment.XDG_CACHE_HOME = "/var/cache/llama-cpp";
}
