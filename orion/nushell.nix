{pkgs, ...}: {
  nushell.autoload."20-orion" = pkgs.writeText "orion.nu" ''
    alias nb = nh os boot
    alias np = run0 systemctl start nix-prune
    def nbu [] { nup; nh os boot }
  '';
}
