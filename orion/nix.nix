{config, ...}: {
  nix.settings = {
    experimental-features = [
      "cgroups"
      "auto-allocate-uids"
    ];
    use-cgroups = true;
    auto-allocate-uids = true;
    allowed-users = ["@wheel"];
    cores = 16;
  };

  programs.nh = {
    enable = true;
    flake = "/home/jack/nixos-config";
  };

  environment.sessionVariables.NH_FLAKE = config.programs.nh.flake;

  systemd = {
    services.nix-prune = {
      startAt = "daily";
      path = [config.nix.package];
      script = ''
        recent=4 series=2
        p=/nix/var/nix/profiles/system
        declare -A seen; del=(); n=0
        for id in $(ls -d $p-*-link | grep -o '[0-9]*-link' | cut -d- -f1 | sort -rn); do
          g=$p-$id-link
          v=$(ls $g/kernel-modules/lib/modules); s=''${v%.*}
          if (( n++ < recent )) || [[ -z ''${seen[$s]:-} && ''${#seen[@]} -lt $series ]] \
             || [[ $g -ef $p || $g -ef /run/booted-system ]]; then
            echo "keep $id linux-$v"
          else
            del+=("$id")
          fi
          seen[$s]=1
        done
        (( ''${#del[@]} )) && nix-env -p $p --delete-generations "''${del[@]}"
        $p/bin/switch-to-configuration boot
        nix-collect-garbage
        nix-store --optimise
      '';
    };
    timers.nix-prune.timerConfig.Persistent = true;

    slices."nix-daemon".sliceConfig.MemoryMax = "28G";
    services.nix-daemon.serviceConfig = {
      Slice = "nix-daemon.slice";
      OOMScoreAdjust = 1000;
    };
  };
}
