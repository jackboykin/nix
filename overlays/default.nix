inputs: let
  pins = builtins.fromJSON (builtins.readFile ./pins.json);
  at = final: pin: pin.${final.stdenv.hostPlatform.system} or pin;
  use = file: pin: final: import file (at final pin) final;
in [
  (import ./verify.nix)
  inputs.rust-overlay.overlays.default
  inputs.run0-tty.overlays.default
  (import ./input.nix inputs.ago "ago")
  (import ./input.nix inputs.quarry "quarry")
  (_: _: {
    ago-src = inputs.ago;
    quarry-src = inputs.quarry;
    stel-src = inputs.stel;
  })
  (use ./agy.nix pins.agy)
  (use ./bramble.nix pins.bramble)
  (use ./bun.nix pins.bun)
  (use ./claude-code.nix pins.claude-code)
  (import ./ffmpeg.nix inputs.ffmpeg)
  (use ./firefox-nightly.nix pins.firefox)
  (use ./ghostty.nix pins.ghostty)
  (use ./libplacebo.nix pins.libplacebo)
  (use ./linux.nix pins.linux)
  (use ./linux-firmware.nix pins.linux-firmware)
  (use ./llvm.nix pins.llvm)
  (use ./mesa.nix pins.mesa)
  (use ./mpv.nix pins.mpv)
  (use ./python.nix pins.python)
  (import ./rex.nix inputs.rex)
  (use ./rex-app.nix pins.rex-app)
  (use ./rustnet.nix pins.rustnet)
  (use ./uv.nix pins.uv)
  (use ./zed.nix pins.zed)
  (final: import ./zig.nix (builtins.mapAttrs (_: at final) {inherit (pins) zig zig-nightly zls;}) final)
]
