{
  config,
  inference,
  pkgs,
  ...
}: let
  model = inference.hf "StillDeadcode/qwen4-35b-a3b-iqr-v4" "d9d4be884da6da7b7b80cdc77fd3de6c38202bee" "qwen4-35b-a3b-iq4r-v4-df2.rad" "22a77600f3848e6697bef8ca68754bc30a5f8e51a539c4a38ae07a61c35d2c43";
  settings = (pkgs.formats.yaml {}).generate "radiance.yaml" {
    server = {
      host = "127.0.0.1";
      inherit (inference) port;
    };
    memory = {
      gpu-headroom-mib = 1024;
      host-headroom-mib = 2048;
      queue-reserve = 2;
    };
    models.${inference.name} = {
      inherit model;
      placement = "expert_tiered";
      host-pool-mib = 15360;
      ngram-placement = "disk";
      mm-max-patches = 0;
      kv-cache-dtype = "i8";
      max-model-len = config.inference.context;
      max-num-seqs = 2;
      max-num-batched-tokens = 4096;
      checkpoint-slots = 64;
      checkpoint-dir = "/var/cache/inference/checkpoints";
      prefix-cache-mib = 1024;
      num-speculative-tokens = 3;
      draft-hybrid = "on";
      ttl = "${toString inference.idle}s";
      park = "unload";
      preload = false;
    };
  };
in {
  inference.context = 524288;

  systemd.services.inference = {
    description = "radiance serving ${inference.name}";
    wantedBy = ["amdgpu.target"];
    bindsTo = ["amdgpu.target"];
    after = ["amdgpu.target"];
    environment = {
      GPU_MAX_ALLOC_PERCENT = "100";
      GPU_MAX_HEAP_SIZE = "100";
    };
    serviceConfig = {
      ExecStart = "${pkgs.radiance}/bin/radiance --config ${settings}";
      CacheDirectory = ["inference" "inference/checkpoints"];
      LimitMEMLOCK = "infinity";
      Restart = "on-failure";
      RestartSec = 10;
      CPUAffinity = "8-11 24-27";
    };
  };
}
