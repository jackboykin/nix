{
  config,
  inference,
  lib,
  pkgs,
  ...
}: let
  quant = "UD-Q6_K_XL";
  part = n: sha256: rec {
    name = "Qwen4-35B-A3B-${quant}-0000${n}-of-00002.gguf";
    path = inference.gguf "${quant}/${name}" sha256;
  };
  model = pkgs.linkFarm "Qwen4-35B-A3B-${quant}" [
    (part "1" "106ea147064cf7844dd3c078c294542cdf71280bb71cd9fed33a3cfebbf41f33")
    (part "2" "537fac733dd303202d4d13e517fd27eb0726b4e6452a45ae6540fa5db067ba0e")
  ];

  file = name: sha256: {
    inherit name;
    path = inference.hf "incoai/Qwen4-35B-A3B-DFlash2" "c5a9152602aa9af9165e518f1df3aa09688217fe" name sha256;
  };
  draft = pkgs.linkFarm "Qwen4-35B-A3B-DFlash2" [
    (file "config.json" "62812584d0cb5a1824a8141d7996cd546a97df952fe785a8e6e0c07e96a0801f")
    (file "model.safetensors" "9b707b7f542bedc150929ccaa303f1d9a86214d9ea8dabdb24f09189373881a1")
  ];

  label = "gui/$(id -u)/scri.inference";
in {
  inference.context = 131072;

  users.users.jack.packages = [
    pkgs.splash
    (pkgs.writeShellScriptBin "inference" ''
      case "''${1:-}" in
        start) exec launchctl kickstart ${label} ;;
        stop) exec launchctl kill TERM ${label} ;;
        *) echo "usage: inference start|stop" >&2 && exit 2 ;;
      esac
    '')
  ];

  launchd.agents.inference = {
    command = [
      (lib.getExe pkgs.splash)
      "serve"
      "--model=unsloth/Qwen4-35B-A3B-GGUF:${quant}"
      "--model-dir=${model}"
      "--draft-model=${draft}"
      "--served-model-name=${inference.name}"
      "--port=${toString inference.port}"
      "--max-context=${toString config.inference.context}"
      "--kv-format=bf16"
      "--cached-states=exact"
      "--idle-release=${toString inference.idle}"
      "--no-webui"
    ];
    more = {
      RunAtLoad = false;
      StandardErrorPath = "/tmp/inference.log";
    };
  };
}
