{pkgs, ...}: {
  programs.nushell.enable = true;

  nushell.autoload."20-orion" = pkgs.writeText "orion.nu" ''
    alias nb = nh os boot
    alias np = run0 systemctl start nix-prune
    def nbu [] { nup; nh os boot }
    def boot-once [name] { systemctl reboot --boot-loader-entry=(systemctl reboot --boot-loader-entry=help | lines | where $it =~ $'-specialisation-($name)-[a-z0-9]+\.efi$' | first) }
    def mesa-boot [] { boot-once mesa }
    def stel-dev [] { boot-once stel-dev }
  '';
}
