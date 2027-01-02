{pkgs, ...}: {
  nix.settings.allowed-users = ["@admin"];

  system.activate = "ln -sfn ${pkgs.writeTextDir "ignore" ""} /nix/.fseventsd\n";

  launchd.daemons.winnow = {
    script = ''
      export PATH=/run/current-system/sw/bin:$PATH
      nix-env -p /nix/var/nix/profiles/system --delete-generations +4
      nix-collect-garbage
      nix-store --optimise
    '';
    more.StartCalendarInterval = [
      {
        Hour = 4;
        Minute = 0;
      }
    ];
  };
}
