# A bare system: what its view is made of, and how it starts
{
  halfsong,
  workshop,
  ...
}: let
  p = workshop.packages;
  inherit (workshop) kit whole;
  usr-old = halfsong.usrWith (halfsong.zlibOf (fetchTarball {
    url = "https://github.com/madler/zlib/releases/download/v1.2.13/zlib-1.2.13.tar.xz";
    sha256 = "sha256-QS188jLxrxy2kYfO2mpiUb7lyrUO67YMvLIVNung1/Q=";
  }));
  # what nothing else here gives
  busybox = workshop.busyboxFor ["awk" "cmp" "diff" "find" "grep" "gunzip" "gzip" "less" "ps" "sed" "sh" "tar" "vi" "wget" "which" "xargs"];
in rec {
  # what every view has: how one gets from one into another, and where services and buses are in all this
  ways = import ../hull/ways.nix {inherit kit;};
  view = viewWith {};
  viewWith = {
    ground ? workshop.ground,
    more ? [], # packages
  }:
    kit.run "view" kit.names (["${./settings}"] ++ ways ++ [busybox ground] ++ whole (with p; [systemd dbus-broker util-linux bash coreutils kmod pam libcap] ++ more));
  # for test/update: before and after an update. Another library, a program more, and services that come and go
  building = workshop.compilers ++ [p.make];
  service = name: kit.tree name [
    (kit.text "lib/systemd/system/${name}.service" "[Service]\nType=oneshot\nExecStart=/usr/bin/${name}\n")
    (kit.text "lib/systemd/user/${name}.service" "[Service]\nType=oneshot\nExecStart=/usr/bin/${name}\n")
    (kit.text "share/dbus-1/services/chain.${name}.service" "[D-BUS Service]\nName=chain.${name}\nExec=/usr/bin/${name}\n")
    (kit.named "bin/${name}" "${workshop.packages.coreutils}/bin/true")
  ];
  before = {more = building ++ [(service "early")];};
  after = {ground = workshop.solid "ground" usr-old; more = building ++ [p.gperf (service "late")];};
}
