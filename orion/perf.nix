{pkgs, ...}: {
  security.wrappers.perf = {
    group = "wheel";
    permissions = "u+rx,g+x";
    source = "${pkgs.perf.package}/bin/perf";
    capabilities = "cap_perfmon,cap_syslog+ep";
  };
}
