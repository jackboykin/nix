{pkgs, ...}: {
  programs.nushell = {
    enable = true;
    configDir = ".config/nushell";
    autoloads = [
      (pkgs.writeTextDir "share/nushell/vendor/autoload/20-orion.nu" ''
        alias nr = nh os switch
        alias nb = nh os boot
        alias np = run0 systemctl start nix-prune
        def nru [] { nu ($env.NH_FLAKE | path join overlays up.nu); nh os switch -u }
        def nbu [] { nu ($env.NH_FLAKE | path join overlays up.nu); nh os boot -u }
        def boot-once [name] { systemctl reboot --boot-loader-entry=(systemctl reboot --boot-loader-entry=help | lines | where $it =~ $'-specialisation-($name)-[a-z0-9]+\.efi$' | first) }
        def stel-boot [] { boot-once stel }
        def stel-dev [] { boot-once stel-dev }
      '')
    ];
  };

  castle.links.".config/nushell/env.nu" = pkgs.writeText "env.nu" ''
    $env.PATH = ($env.PATH | append $"($env.HOME)/.local/bin" | uniq)
  '';
}
