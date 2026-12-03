{pkgs, ...}: {
  # nixos asserts this for a login shell; the config itself lives in user/
  programs.nushell.enable = true;

  nushell.autoloads = [
    (pkgs.writeTextDir "share/nushell/vendor/autoload/20-orion.nu" ''
      alias nb = nh os boot
      alias np = run0 systemctl start nix-prune
      def nbu [] { nup; nh os boot }
      def boot-once [name] { systemctl reboot --boot-loader-entry=(systemctl reboot --boot-loader-entry=help | lines | where $it =~ $'-specialisation-($name)-[a-z0-9]+\.efi$' | first) }
      def stel-boot [] { boot-once stel }
      def stel-dev [] { boot-once stel-dev }
    '')
  ];
}
