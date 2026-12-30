# hull

orion without a NixOS module. nixpkgs still gives the packages and the module system's own library.

- `hull/default.nix` evaluates `all/`, `orion/` and `hull/parts/`. An option nobody declares is an error.
- `hull/units.nix` writes systemd units. Where upstream or a package has a unit of that name, ours becomes a drop-in.
- `hull/upstream.json` names the units taken from systemd itself.
- `hull/parts/` builds the rest: accounts, `/etc`, the profile, the boot image, the network, login and the system directory.

A package in `system.daemons` brings its units, udev rules, D-Bus files and commands with it. What a daemon needs beyond that is in `orion/`.

`/etc` is a read-only image. The machine's id lives in `/var/lib/machine-id`, and the last password file sops wrote in `/var/lib/shadow`.

- `vm/run.sh` boots it from bcachefs on LUKS, logs in, tries the firewall and switches to another system while running.

After a systemd update, look at what it ships that `upstream.json` does not name.
