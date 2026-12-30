# hull

orion on as little of NixOS as it needs.

- `hull/modules.json`: the NixOS modules still in use
- `hull/parts/`: what replaces the rest
- `hull/parts/absent.json`: answers for modules that ask after a missing one; a setting that disagrees is an error
- `hull/ignored.json`: settings that may reach no module; any other is an error

`orion` in `default.nix` is the system. Building it applies both checks.

- `vm/run.sh` boots it, unlocks a disk, logs in and tries the firewall. `vm/run.sh stock-vm` does the same to stock NixOS.
- `chart/cull.py MODULE...` tries to drop modules.
- `chart/compare.sh` shows what went with them.

Run the last two together: evaluation does not notice the loss of what a module gave unasked.

`/etc` is read-only. The machine's id lives in `/var/lib/machine-id`, and the last password file sops wrote in `/var/lib/shadow`.
