# The days something new is lived with, and with what. `was` is what there is, `now` what is new: a whole copy of this repository
# each. A day is a derivation that says nothing but that it was lived, so one that has been is not lived again
{
  was,
  now,
}: let
  inherit (builtins) fromJSON mapAttrs readFile toFile toJSON;
  p = import (import ../packages/pin.nix (fromJSON (readFile ../pins.json)).nixpkgs) {system = "x86_64-linux";};
  before = import was;
  after = import now;

  # starts in a view by our kernel and initrd. The kernel's own modules are in the view
  booted = c: let
    inherit (c.orion.config.system.build) kernel;
  in {
    qemu = p.qemu_kvm;
    inherit kernel;
    image = kernel.kernel;
    initrd = c.workshop.initrd {inherit kernel; modules = ["9p" "9pnet_virtio" "virtio_net" "virtio_pci" "virtio_rng"];};
  };
  orion = c: modules: (c.tested modules).config.system.build.toplevel;
  # without its desktop, and one of two that differ
  light = at: which: orion (import at) [{disabledModules = map (f: at + "/orion/${f}.nix") ["plasma" "kwi"];} (import (at + "/test/which.nix") which)];
  bare = c: which: let
    s = import ./bare.nix c;
    more = [c.orion.config.system.build.kernel];
  in
    s.viewWith (which s // {more = (which s).more or [] ++ more;});

  spoken = mapAttrs (_: mapAttrs (_: part: "${part}"));
  day = name: files: given: dayWith name files given {};
  dayWith = name: files: given: more:
    derivation ({
        name = "day-${name}";
        system = "x86_64-linux";
        builder = "${p.python3}/bin/python3";
        args = ["${builtins.path {
          name = "day";
          path = ./.;
          filter = file: _: builtins.elem (baseNameOf file) ([name "machine.py"] ++ files);
        }}/${name}"];
        requiredSystemFeatures = ["kvm"];
        __structuredAttrs = true;
      }
      // spoken given
      // more)
    // {by-hand = p.writeText "given" (toJSON (spoken given));};
in {
  update = day "update" ["more.cc"] {parts = booted after // {a = bare after (s: s.before); b = bare after (s: s.after);};};
  orion = day "orion" ["starts"] {
    was = booted before // {a = light was "a";};
    parts = booted after // {b = light now "b";};
  };
  desktop = day "desktop" [] {parts = booted after // {a = orion after [./desktop.nix];};};
  boot = let
    a = light now "a";
    b = light now "b";
  in
    dayWith "boot" [] {
      parts =
        booted after
        // {
          inherit a b;
          line = toFile "line" (toString after.orion.config.boot.line);
          fstab = after.orion.config.environment.etc.fstab.source;
          inherit (p) swtpm mtools;
          util = p.util-linux.bin;
          ssl = p.openssl.bin;
          vars = p.python3Packages.virt-firmware;
          ovmf = p.OVMFFull.fd;
        };
    } {
      exportReferencesGraph.store = ["${a}" "${b}"];
    };
  bare = day "bare" [] {parts = booted after // {view = bare after (_: {});};};
}
