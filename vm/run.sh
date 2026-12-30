#!/bin/sh
# vm/run.sh [vm|stock-vm]
cd "$(dirname "$0")/.." || exit
o=$(nix build --impure --no-link --print-out-paths --expr "(import ./.).${1:-vm}.config.system.build.vm" 2>/tmp/e2) || { grep -v '^ *|' /tmp/e2 | tail -8; exit 1; }
export CRYPTSETUP=$(nix build --impure --no-link --print-out-paths --expr '(import ./.).stock.pkgs.cryptsetup.bin' 2>/dev/null)/bin/cryptsetup
exec python3 vm/run.py $o/bin/run-orion-vm
