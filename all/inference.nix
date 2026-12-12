{
  lib,
  pkgs,
  ...
}: let
  hf = repo: rev: file: sha256:
    pkgs.fetchurl {
      url = "https://huggingface.co/${repo}/resolve/${rev}/${file}";
      inherit sha256;
    };
in {
  options.inference.context = lib.mkOption {
    type = lib.types.ints.positive;
    description = "Tokens of context the host's server holds, and its clients may use.";
  };

  config._module.args.inference = {
    inherit hf;
    gguf = hf "unsloth/Qwen4-35B-A3B-GGUF" "3260a77d6f04ad2a5b227b1915b6a1d148140fad";
    name = "Qwen4-35B-A3B";
    port = 9931;
    idle = 900;
  };
}
