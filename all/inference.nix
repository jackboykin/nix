{pkgs, ...}: let
  hf = repo: rev: file: sha256:
    pkgs.fetchurl {
      url = "https://huggingface.co/${repo}/resolve/${rev}/${file}";
      inherit sha256;
    };
in {
  _module.args.inference = {
    inherit hf;
    gguf = hf "unsloth/Qwen4-35B-A3B-GGUF" "3260a77d6f04ad2a5b227b1915b6a1d148140fad";
    name = "Qwen4-35B-A3B";
    port = 9931;
    context = 131072;
    idle = 900;
  };
}
