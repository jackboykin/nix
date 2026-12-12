inputs: let
  pins = (builtins.fromJSON (builtins.readFile ../pins.json)).packages;
  at = final: pin: pin.${final.stdenv.hostPlatform.system} or pin;
  use = file: pin: final: import file (at final pin) final;
in [
  (import ./verify.nix)
  inputs.rust-overlay.overlays.default
  inputs.writ.overlays.default
  inputs.ago.overlays.default
  inputs.quarry.overlays.default
  (use ./agy.nix pins.agy)
  (use ./bramble.nix pins.bramble)
  (use ./bun.nix pins.bun)
  (use ./claude-code.nix pins.claude-code)
  (import ./discord-phoenix.nix {
    inherit (inputs) phoenix-patcher;
    pin = pins.discord-phoenix;
  })
  (import ./ffmpeg.nix inputs.ffmpeg)
  (use ./firefox-nightly.nix pins.firefox)
  (use ./ghostty.nix pins.ghostty)
  (import ./kwi.nix inputs.kwi)
  (use ./libghostty-vt.nix pins.libghostty-vt)
  (use ./libplacebo.nix pins.libplacebo)
  (use ../orion/kernel pins.linux)
  (use ./linux-firmware.nix pins.linux-firmware)
  (import ./little-arms.nix inputs.little-arms)
  (use ./llvm.nix pins.llvm)
  (use ./mesa.nix pins.mesa)
  (use ./mpv.nix pins.mpv)
  (import ./pi.nix inputs.pi)
  (use ./python.nix pins.python)
  (import ./rex.nix inputs.rex)
  (import ./radiance.nix inputs.radiance)
  (use ./rocm.nix pins.rocm)
  (import ./rustingstrata.nix inputs.rustingstrata)
  (use ./splash.nix pins.splash)
  (use ./rustnet.nix pins.rustnet)
  (use ./uv.nix pins.uv)
  (use ./zed.nix pins.zed)
  (final: import ./zig.nix (builtins.mapAttrs (_: at final) {inherit (pins) zig zig-nightly zls;}) final)
]
