inputs: let
  pins = builtins.fromJSON (builtins.readFile ./pins.json);
in [
  (import ./verify.nix)
  inputs.rust-overlay.overlays.default
  inputs.quarry.overlays.default
  (import ./agy.nix pins.agy)
  (import ./bramble.nix pins.bramble)
  (import ./bun.nix pins.bun)
  (import ./claude-code.nix pins.claude-code)
  (import ./ghostty.nix pins.ghostty)
  (import ./python.nix pins.python)
  (_: _: {quarry-src = inputs.quarry;})
  (final: _: {inherit (inputs.rex.packages.${final.stdenv.hostPlatform.system}) rex;})
  (import ./rex-app.nix pins.rex-app)
  (import ./rustnet.nix pins.rustnet)
  (import ./tailscale.nix pins.tailscale)
  (import ./uv.nix pins.uv)
  (import ./zed.nix pins.zed)
  (import ./zig.nix {inherit (pins) zig zig-nightly zls;})
]
