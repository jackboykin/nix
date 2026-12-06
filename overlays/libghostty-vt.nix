pin: final: _: let
  verify = file: final.verify.minisign file ../keys/ghostty.pub;
in {
  libghostty-vt = final.stdenv.mkDerivation {
    pname = "libghostty-vt";
    inherit (pin) version;

    srcs = [
      (verify pin)
      (verify pin.deps)
    ];
    sourceRoot = "libghostty-vt-${pin.version}";

    nativeBuildInputs = [final.zig_0_17];

    dontSetZigDefaultFlags = true;
    zigBuildFlags = [
      "--system"
      "../libghostty-vt-${pin.version}-deps"
      "-Dcpu=baseline"
      "-Doptimize=ReleaseFast"
    ];
  };
}
