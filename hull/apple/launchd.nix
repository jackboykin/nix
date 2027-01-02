{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  cfg = config.launchd;
  label = name: "scri.${name}";

  job = {
    options = {
      command = opt (types.listOf types.str) [];
      script = opt types.lines "";
      more = opt (types.attrsOf types.raw) {}; # as launchd.plist(5) calls it
    };
  };
  jobs = opt (types.attrsOf (types.submodule job)) {};
  plist = name: job: let
    command =
      if job.script == ""
      then job.command
      else ["${pkgs.writeShellScript name "set -euo pipefail\n${job.script}"}"];
  in
    pkgs.writeText "${label name}.plist" (lib.generators.toPlist {escape = true;} (
      {
        Label = label name;
        # the store is a volume of its own, and may come later than who is in it
        ProgramArguments = ["/bin/sh" "-c" "/bin/wait4path /nix/store && exec \"$@\"" "sh"] ++ command;
        RunAtLoad = !(job.more ? StartCalendarInterval);
      }
      // job.more
    ));
  farm = name: jobs: pkgs.linkFarm name (lib.mapAttrs' (name: job: lib.nameValuePair "${label name}.plist" (plist name job)) jobs);
  gui = "gui/${toString config.users.users.${config.system.primaryUser}.uid}";
  home = config.users.users.${config.system.primaryUser}.home;
in {
  options.launchd = {
    daemons = jobs;
    agents = jobs;
  };

  config.system = {
    content = {
      "Library/LaunchDaemons" = farm "daemons" cfg.daemons;
      "user/Library/LaunchAgents" = farm "agents" cfg.agents;
    };

    activate = ''
      # jobs DOMAIN WHERE WHICH: those that are gone end, and those that are new or different begin
      jobs() {
        for file in "$old/$3"/*.plist; do
          job=$(basename "$file" .plist)
          [ -e "$file" ] && ! cmp -s "$new/$3/$job.plist" "$2/$job.plist" || continue
          say "$job ends"; launchctl bootout "$1/$job" 2>/dev/null || true; rm -f "$2/$job.plist"
        done
        for file in "$new/$3"/*.plist; do
          job=$(basename "$file" .plist)
          [ ! -e "$2/$job.plist" ] || ! launchctl print "$1/$job" >/dev/null 2>&1 || continue
          say "$job begins"; mkdir -p "$2"; cp -f "$file" "$2/$job.plist"; chmod 644 "$2/$job.plist"
          # one that was told to end may not have yet
          for try in 1 2 3 4 5 6 7 8 9 10; do ! launchctl bootstrap "$1" "$2/$job.plist" 2>/dev/null || break; [ $try != 10 ] || say "$job does not"; sleep .5; done
        done
      }
      jobs system /Library/LaunchDaemons Library/LaunchDaemons
      jobs ${gui} ${home}/Library/LaunchAgents user/Library/LaunchAgents
      chown ${config.system.primaryUser} ${home}/Library/LaunchAgents/scri.*.plist 2>/dev/null || true
    '';
  };
}
