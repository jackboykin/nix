inputs: let
  pins = (builtins.fromJSON (builtins.readFile ../../pins.json)).packages;
  at = final: pin: pin.${final.stdenv.hostPlatform.system} or pin;
  use = file: pin: final: import file (at final pin) final;
in [
  (import ./verify.nix)
  inputs.rust-overlay.overlays.default
  inputs.writ.overlays.default
  inputs.memo.overlays.default
  inputs.quarry.overlays.default
  (use ./agy.nix pins.agy)
  (use ./bun.nix pins.bun)
  (use ./claude-code.nix pins.claude-code)
  (import ./ffmpeg.nix inputs.ffmpeg)
  (use ./libplacebo.nix pins.libplacebo)
  (use ./mpv.nix pins.mpv)
  (import ./nib.nix inputs.nib)
  (import ./pi.nix inputs.pi)
  (use ./python.nix pins.python)
  (import ./rex.nix inputs.rex)
  (use ./splash.nix pins.splash)
  (use ./uv.nix pins.uv)
  (final: import ./zig.nix (builtins.mapAttrs (_: at final) {inherit (pins) zig zig-nightly zls;}) final)
]
