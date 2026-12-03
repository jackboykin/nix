inputs: let
  pins = builtins.fromJSON (builtins.readFile ./pins.json);
in [
  (import ./verify.nix)
  inputs.rust-overlay.overlays.default
  (import ../../overlays/input.nix inputs.ago "ago")
  (import ../../overlays/input.nix inputs.quarry "quarry")
  (import ./agy.nix pins.agy)
  (import ./bramble.nix pins.bramble)
  (import ./bun.nix pins.bun)
  (import ./claude-code.nix pins.claude-code)
  (import ./ghostty.nix pins.ghostty)
  (import ./python.nix pins.python)
  (_: _: {
    ago-src = inputs.ago;
    quarry-src = inputs.quarry;
  })
  (import ../../overlays/rex.nix inputs.rex)
  (import ./rex-app.nix pins.rex-app)
  (import ./rustnet.nix pins.rustnet)
  (import ./uv.nix pins.uv)
  (import ./zed.nix pins.zed)
  (import ./zig.nix {inherit (pins) zig zig-nightly zls;})
]
