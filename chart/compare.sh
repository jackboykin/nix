#!/bin/sh
# everything stock provides that the hull does not, and back
cd "$(dirname "$0")/.." || exit
for w in stock orion; do for p in etc initialRamdisk; do
  nix build --impure --no-link --print-out-paths --expr "(import ./.).$w.config.system.build.$p" >/tmp/$w.$p 2>/tmp/e2 || { tail -4 /tmp/e2; exit 1; }
done
nix build --impure --no-link --print-out-paths --expr "(import ./.).$w.config.system.path" >/tmp/$w.sw 2>/tmp/e2 || tail -4 /tmp/e2
python3 chart/initrd.py $(cat /tmp/$w.initialRamdisk) >/tmp/rd.$w.l
(cd $(cat /tmp/$w.sw); find -L . -maxdepth 3 -not -path './share/*/*' | sort) >/tmp/sw.$w.l; done
echo "== etc"; python3 chart/diff.py $(cat /tmp/stock.etc)/etc $(cat /tmp/orion.etc)/etc | grep -vE 'pam.d|logrotate|userborn|lastlog2|sysusers|\.(mode|uid|gid)$'
echo "== initrd"; diff /tmp/rd.stock.l /tmp/rd.orion.l | grep '^[<>]' | cut -c1-110 | grep -vE 'bcache-tools|libfido2|libcbor|pcsclite'
echo "== sw"; diff /tmp/sw.stock.l /tmp/sw.orion.l | grep '^[<>]' | grep -v completions | awk '{print $1 $2}' | paste -sd' ' | fold -sw 200
