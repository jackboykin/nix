inputs: let
  pins = builtins.fromJSON (builtins.readFile ../../pins.json);
in [
  (import ./verify.nix)
  inputs.rust-overlay.overlays.default
  inputs.writ.overlays.default
  inputs.memo.overlays.default
  inputs.quarry.overlays.default
  (import ./agy.nix pins.agy)
  (import ./bun.nix pins.bun)
  (import ./claude-code.nix pins.claude-code)
  (import ./ffmpeg.nix inputs.ffmpeg)
  (import ./libplacebo.nix pins.libplacebo)
  (import ./mpv.nix pins.mpv)
  (import ./nib.nix inputs.nib)
  (import ./pi.nix inputs.pi)
  (import ./python.nix pins.python)
  (import ./rex.nix inputs.rex)
  (import ./splash.nix pins.splash)
  (import ./uv.nix pins.uv)
  (import ./zig.nix pins)
]
