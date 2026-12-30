#!/bin/sh
# boot the system in a vm, log in, and print what the probe in it says
cd "$(dirname "$0")/.." || exit
vm=$(nix build --impure --no-link --print-out-paths --expr '(import ./.).vm.config.system.build.vm') || exit
CRYPTSETUP=$(nix build --impure --no-link --print-out-paths --expr '(import ./.).orion.pkgs.cryptsetup.bin' 2>/dev/null)/bin/cryptsetup
export CRYPTSETUP
exec python3 vm/run.py "$vm"
